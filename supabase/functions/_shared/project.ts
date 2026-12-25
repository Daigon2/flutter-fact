/** What a function does inside its own project: call SQL functions, keep files. */

import { type FunctionSetup, readText, record, Refusal } from './http.ts';

const TIMEOUT = 15_000;
const MAX_ANSWER_BYTES = 256 * 1024;

/** The code and words of an SQL function that said no. */
export class SqlRefusal extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

/** May do what no app may do. */
export function secretKey(env: FunctionSetup['env']): string | null {
  try {
    const key = record(JSON.parse(env('SUPABASE_SECRET_KEYS') ?? '{}')).default;
    if (typeof key === 'string' && key !== '') {
      return key;
    }
  } catch {
    // Falls through to the old key.
  }
  return env('SUPABASE_SERVICE_ROLE_KEY') || null;
}

export class Project {
  readonly #setup: FunctionSetup;

  constructor(setup: FunctionSetup) {
    this.#setup = setup;
  }

  /** Calls an SQL function as the person who sent `request`, with their rights. */
  callAs(request: Request, name: string, parameters: Record<string, unknown>): Promise<unknown> {
    const apikey = request.headers.get('apikey') ?? '';
    const token = /^Bearer (\S+)$/i.exec(request.headers.get('authorization') ?? '')?.[1];
    if (token === undefined || token === apikey) {
      throw new Refusal('sign_in_required');
    }
    return this.#rpc(name, parameters, { apikey, authorization: `Bearer ${token}` });
  }

  /** Calls an SQL function that only the server may call. */
  async callAsServer(name: string, parameters: Record<string, unknown>): Promise<unknown> {
    try {
      return await this.#rpc(name, parameters, this.#serverHeaders());
    } catch (error) {
      // Whatever it is, the person asking cannot change it.
      throw error instanceof SqlRefusal ? new Refusal('upstream_down') : error;
    }
  }

  /** Puts a JPEG there, over an older one of the same name. */
  async store(bucket: string, path: string, bytes: Uint8Array<ArrayBuffer>, cacheControl: string): Promise<void> {
    const answer = await this.#send(`/storage/v1/object/${bucket}/${path}`, {
      method: 'POST',
      headers: {
        ...this.#serverHeaders(),
        'content-type': 'image/jpeg',
        'cache-control': cacheControl,
        'x-upsert': 'true',
      },
      body: bytes,
    });
    if (!answer.ok) {
      throw new Refusal('upstream_down');
    }
  }

  /** Reads a file; `null` if there is none. How large it may be is up to its bucket. */
  async load(bucket: string, path: string): Promise<Uint8Array<ArrayBuffer> | null> {
    const answer = await this.#send(`/storage/v1/object/${bucket}/${path}`, { method: 'GET', headers: this.#serverHeaders() });
    if (answer.ok) {
      return new Uint8Array(await answer.arrayBuffer());
    }
    // The storage says 400 to a missing file and puts the 404 into the body.
    const body = await readText(answer.body, MAX_ANSWER_BYTES);
    if (answer.status === 404 || body?.includes('not_found')) {
      return null;
    }
    throw new Refusal('upstream_down');
  }

  /** Deletes files. Those already gone are fine. */
  async remove(bucket: string, paths: string[]): Promise<void> {
    if (paths.length === 0) {
      return;
    }
    const answer = await this.#send(`/storage/v1/object/${bucket}`, {
      method: 'DELETE',
      headers: { ...this.#serverHeaders(), 'content-type': 'application/json' },
      body: JSON.stringify({ prefixes: paths }),
    });
    if (!answer.ok) {
      throw new Refusal('upstream_down');
    }
  }

  async #rpc(name: string, parameters: Record<string, unknown>, headers: Record<string, string>): Promise<unknown> {
    const answer = await this.#send(`/rest/v1/rpc/${name}`, {
      method: 'POST',
      headers: { ...headers, 'content-type': 'application/json' },
      body: JSON.stringify(parameters),
    });
    let body: unknown;
    try {
      body = JSON.parse(await readText(answer.body, MAX_ANSWER_BYTES) ?? '');
    } catch {
      throw new Refusal('upstream_down');
    }
    if (answer.ok) {
      return body;
    }
    if (answer.status === 401) {
      throw new Refusal('sign_in_required');
    }
    const { code, message } = record(body);
    throw new SqlRefusal(String(code), String(message));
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
