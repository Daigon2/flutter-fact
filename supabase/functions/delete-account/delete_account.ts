import { type FunctionSetup, handlerFor, onlyFields, Refusal, reply } from '../_shared/http.ts';
import { AccountServer } from './account_server.ts';

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

/**
 * Deletes the account of the person who calls: `{"operation_id": "<uuid>"}`, with
 * `"remove_stories": true` also what they have published. The database asks for a
 * sign-in of the last ten minutes, so an old or stolen token is not enough.
 *
 * Step one closes it, and from then on it can do nothing any more. If a later
 * step fails, the answer is 202 and the scheduled run finishes the rest. Every
 * step can be repeated, so the same call again is always safe.
 *
 * `{"action": "sweep"}` is that run. It takes no more than the public key,
 * because it only ever touches accounts their owners have closed. It answers how
 * many it had to leave open; which ones and why is in `private.account_closures`.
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
        case 'sweep': {
          const open = await sweep(server);
          return { state: open === 0 ? 'done' : 'open', open };
        }
        default:
          throw new Refusal('invalid_request');
      }
    }
    onlyFields(body, ['operation_id', 'remove_stories']);
    const { operation_id: operation, remove_stories: removeStories = false } = body;
    if (typeof operation !== 'string' || !UUID.test(operation) || typeof removeStories !== 'boolean') {
      throw new Refusal('invalid_request');
    }
    server.requireSession(request);
    // With a secret key that does not work, an account would be closed and never deleted.
    await server.checkSetup();
    const { account, state, run } = await server.close(request, operation, removeStories);
    if (state === 'deleted' || (run && await erase(server, account))) {
      return { state: 'deleted' };
    }
    return reply({ state: 'closed' }, 202);
  });
}

/** Whether everything is gone. The order matters: each step refuses without the one before. */
async function erase(server: AccountServer, account: string): Promise<boolean> {
  const steps: [string, () => Promise<unknown>][] = [
    ['files', () => server.removeFiles(account)],
    ['data', () => server.call('erase_closed_account', { p_user: account })],
    ['login', () => server.deleteLogin(account)],
    ['finish', () => server.call('finish_account_erasure', { p_user: account })],
  ];
  for (const [name, step] of steps) {
    try {
      await step();
    } catch {
      // The next run does it. Without this note it does as well.
      await server.call('note_erasure_problem', { p_user: account, p_problem: name }).catch(() => {});
      return false;
    }
  }
  return true;
}

/** How many accounts it could not finish. */
async function sweep(server: AccountServer): Promise<number> {
  const accounts = await server.call('list_open_erasures', {});
  let open = 0;
  for (const account of Array.isArray(accounts) ? accounts : []) {
    if (!await erase(server, String(account))) {
      open++;
    }
  }
  return open;
}
