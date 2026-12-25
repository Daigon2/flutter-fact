/** The steps of a deletion that need the project itself: database, storage, sign-in service. */

import { type FunctionSetup, readText, Refusal } from '../_shared/http.ts';

const TIMEOUT = 15_000;
const MAX_ANSWER_BYTES = 1024 * 1024;

/** The database names at most 1000 files at a time, which is also what the storage deletes at once. */
const MAX_FILE_ROUNDS = 50;

export interface ClosedAccount {
  account: string;
  state: 'closed' | 'deleted';
  /** Whether this call should do the rest. `false` while another one is at it. */
  run: boolean;
}

export class AccountServer {
  readonly #setup: FunctionSetup;

  constructor(setup: FunctionSetup) {
    this.#setup = setup;
  }

  /**
   * Closes the account with the token of the person. Which one it is comes out
   * of the checked token, never out of the question.
   */
  async close(request: Request, operation: string, removeStories: boolean): Promise<ClosedAccount> {
    const { apikey, token } = this.requireSession(request);
    const answer = await this.#rpc('close_my_account', { p_operation: operation, p_remove_stories: removeStories }, { apikey, authorization: `Bearer ${token}` });
    const { account_id, state, run } = fieldsOf(fieldsOf(answer).data);
    if (typeof account_id !== 'string' || (state !== 'closed' && state !== 'deleted')) {
      throw new Refusal('upstream_down');
    }
    return { account: account_id, state, run: run === true };
  }

  /** The public key is no session. Whether the token is any good, only the database knows. */
  requireSession(request: Request): { apikey: string; token: string } {
    const apikey = request.headers.get('apikey') ?? '';
    const token = /^Bearer (\S+)$/i.exec(request.headers.get('authorization') ?? '')?.[1];
    if (token === undefined || token === apikey) {
      throw new Refusal('sign_in_required');
    }
    return { apikey, token };
  }

  /** Calls an SQL function that only the server may call. */
  call(name: string, parameters: Record<string, unknown>): Promise<unknown> {
    return this.#rpc(name, parameters, this.#serverHeaders());
  }


  /** The database refuses this call by its own rule only if function and key are both right. */
  async checkSetup(): Promise<void> {
    const answer = await this.#send('/rest/v1/rpc/erase_closed_account', {
      method: 'POST',
      headers: { ...this.#serverHeaders(), 'content-type': 'application/json' },
      body: JSON.stringify({ p_user: null }),
    });
    if (fieldsOf(await bodyOf(answer)).message !== 'account not closed') {
      throw new Refusal('not_configured');
    }
  }

  /** Before the login: the storage may refuse to let its owner go. */
  async removeFiles(account: string): Promise<void> {
    for (let round = 0; round < MAX_FILE_ROUNDS; round++) {
      const buckets = Object.entries(fieldsOf(await this.call('list_account_files', { p_user: account })));
      if (buckets.length === 0) {
        return;
      }
      for (const [bucket, names] of buckets) {
        const answer = await this.#send(`/storage/v1/object/${encodeURIComponent(bucket)}`, {
          method: 'DELETE',
          headers: { ...this.#serverHeaders(), 'content-type': 'application/json' },
          body: JSON.stringify({ prefixes: names }),
        });
        await answer.body?.cancel();
        if (!answer.ok) {
          throw new Refusal('upstream_down');
        }
      }
    }
    throw new Refusal('upstream_down');
  }

  /** For good, with sessions and sign-in methods. A login that is gone already is fine. */
  async deleteLogin(account: string): Promise<void> {
    const answer = await this.#send(`/auth/v1/admin/users/${encodeURIComponent(account)}`, {
      method: 'DELETE',
      headers: { ...this.#serverHeaders(), 'content-type': 'application/json' },
      body: JSON.stringify({ should_soft_delete: false }),
    });
    await answer.body?.cancel();
    if (!answer.ok && answer.status !== 404) {
      throw new Refusal('upstream_down');
    }
  }

  async #rpc(name: string, parameters: Record<string, unknown>, headers: Record<string, string>): Promise<unknown> {
    const answer = await this.#send(`/rest/v1/rpc/${name}`, {
      method: 'POST',
      headers: { ...headers, 'content-type': 'application/json' },
      body: JSON.stringify(parameters),
    });
    const body = await bodyOf(answer);
    if (answer.ok) {
      return body;
    }
    throw refusalOf(answer.status, fieldsOf(body));
  }

  async #send(path: string, init: RequestInit): Promise<Response> {
    const address = this.#setup.env('SUPABASE_URL')?.replace(/\/+$/, '');
    if (!address) {
      throw new Refusal('not_configured');
    }
    try {
      return await this.#setup.fetch(address + path, { ...init, signal: AbortSignal.timeout(TIMEOUT) });
    } catch {
      throw new Refusal('upstream_down');
    }
  }

  #serverHeaders(): Record<string, string> {
    const key = secretKey(this.#setup.env);
    if (key === null) {
      throw new Refusal('not_configured');
    }
    // The new keys are no JWTs and belong into `apikey` alone.
    return { apikey: key, ...(key.startsWith('sb_') ? {} : { authorization: `Bearer ${key}` }) };
  }
}

/** `null` for the functions that give nothing back. */
async function bodyOf(answer: Response): Promise<unknown> {
  try {
    const text = await readText(answer.body, MAX_ANSWER_BYTES);
    return text === '' ? null : JSON.parse(text ?? '');
  } catch {
    throw new Refusal('upstream_down');
  }
}

/**
 * 503 promises the app that nothing has happened. That is only true where the
 * database has said no. Everything else is 502, and the app does not know.
 */
function refusalOf(status: number, { code, message }: Record<string, unknown>): Refusal {
  switch (code) {
    case '42501':
      return new Refusal(message === 'account required' ? 'guest' : message === 'recent sign-in required' ? 'recent_sign_in_required' : 'sign_in_required');
    case '55000':
      return new Refusal(message === 'active role must be revoked before account deletion' ? 'active_role' : 'upstream_down');
    case 'PGRST202':
      return new Refusal('not_configured');
    default:
      return new Refusal(status === 401 ? 'sign_in_required' : 'upstream_down');
  }
}

function secretKey(env: FunctionSetup['env']): string | null {
  try {
    const key = fieldsOf(JSON.parse(env('SUPABASE_SECRET_KEYS') ?? '{}')).default;
    if (typeof key === 'string' && key !== '') {
      return key;
    }
  } catch {
    // Falls through to the old key.
  }
  return env('SUPABASE_SERVICE_ROLE_KEY') || null;
}

function fieldsOf(value: unknown): Record<string, unknown> {
  return typeof value === 'object' && value !== null ? value as Record<string, unknown> : {};
}
