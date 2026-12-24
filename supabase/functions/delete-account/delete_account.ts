import { type FunctionSetup, handlerFor, onlyFields, Refusal, reply } from '../_shared/http.ts';
import { AccountServer } from './account_server.ts';

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

/**
 * Deletes the account of the person who calls: `{"operation_id": "<uuid>"}`.
 *
 * Step one closes it, and from then on it can do nothing any more. If a later
 * step fails, the answer is 202 and the scheduled run finishes the rest. Every
 * step can be repeated, so the same call again is always safe.
 *
 * `{"action": "sweep"}` is that run. It takes no more than the public key,
 * because it only ever touches accounts their owners have closed.
 * `{"action": "ready"}` tells the app whether all of this is set up.
 */
export function deleteAccountHandler(setup: FunctionSetup): (request: Request) => Promise<Response> {
  const server = new AccountServer(setup);
  return handlerFor(setup, async (body, request) => {
    if (body.action !== undefined) {
      onlyFields(body, ['action']);
      switch (body.action) {
        case 'ready':
          await server.checkSetup();
          return { state: 'ready' };
        case 'sweep':
          await sweep(server);
          return { state: 'done' };
        default:
          throw new Refusal('invalid_request');
      }
    }
    onlyFields(body, ['operation_id']);
    if (typeof body.operation_id !== 'string' || !UUID.test(body.operation_id)) {
      throw new Refusal('invalid_request');
    }
    // Without the secret key an account could be closed and never deleted.
    server.requireSecretKey();
    const { account, state, run } = await server.close(request, body.operation_id);
    if (state === 'deleted' || (run && await erase(server, account))) {
      return { state: 'deleted' };
    }
    return reply({ state: 'closed' }, 202);
  });
}

/** Whether everything is gone. The order matters: each step refuses without the one before. */
async function erase(server: AccountServer, account: string): Promise<boolean> {
  try {
    await server.removeFiles(account);
    await server.call('erase_closed_account', { p_user: account });
    await server.deleteLogin(account);
    await server.call('finish_account_erasure', { p_user: account });
    return true;
  } catch {
    // The next run does it. Which step it was shows in `private.account_closures`.
    return false;
  }
}

async function sweep(server: AccountServer): Promise<void> {
  const accounts = await server.call('list_open_erasures', {});
  for (const account of Array.isArray(accounts) ? accounts : []) {
    await erase(server, String(account));
  }
}
