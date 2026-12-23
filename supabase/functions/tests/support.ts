/** Test doubles for the functions. Nothing here reaches a network. */

import type { FunctionSetup } from '../_shared/http.ts';

export const APP_KEY = 'sb_publishable_test';
export const PROVIDER_KEY = 'provider-key-for-tests';

export interface SentRequest {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: string | null;
  redirect: string | undefined;
}

export class FakeProvider {
  readonly requests: SentRequest[] = [];
  answer: (signal: AbortSignal | null | undefined) => Response | Promise<Response>;

  constructor(answer: FakeProvider['answer']) {
    this.answer = answer;
  }

  static json(body: unknown, status = 200): FakeProvider {
    return new FakeProvider(() => Response.json(body, { status }));
  }

  readonly fetch = async (url: string, init: RequestInit): Promise<Response> => {
    this.requests.push({
      url,
      method: init.method ?? 'GET',
      headers: Object.fromEntries(new Headers(init.headers).entries()),
      body: (init.body as string | undefined) ?? null,
      redirect: init.redirect,
    });
    return await this.answer(init.signal);
  };
}

export function post(
  body: string,
  headers: Record<string, string> = {},
  withKey = true,
): Request {
  return new Request('http://localhost/function', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      ...(withKey ? { apikey: APP_KEY } : {}),
      ...headers,
    },
    body,
  });
}

export function setup(
  create: (setup: FunctionSetup) => (request: Request) => Promise<Response>,
  provider: FakeProvider,
  env: Record<string, string | undefined> = {},
) {
  const clock = { now: 1_000_000 };
  const variables: Record<string, string | undefined> = {
    SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: APP_KEY }),
    ORS_API_KEY: PROVIDER_KEY,
    ...env,
  };
  const handler = create({
    env: (name) => variables[name],
    fetch: provider.fetch,
    now: () => clock.now,
  });
  return {
    clock,
    handler,
    provider,
    variables,
    ask: (body: unknown, headers: Record<string, string> = {}) =>
      handler(post(JSON.stringify(body), headers)),
  };
}
