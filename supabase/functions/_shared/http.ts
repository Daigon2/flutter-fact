/**
 * What all functions share: who may ask, how a question is read and how an
 * answer or a refusal looks. Plain web APIs, so `node --test` can run it.
 *
 * Nothing in here or in the functions writes to the log. The platform itself
 * records method, path and status of every call, which is why questions come in
 * the body of a POST and never in the address.
 */

/** Everything a function needs from its surroundings. */
export interface FunctionSetup {
  env: (name: string) => string | undefined;
  fetch: (url: string, init: RequestInit) => Promise<Response>;
  /** Milliseconds. */
  now: () => number;
}

/** What the app gets to read when there is no answer. */
export type RefusalCode = keyof typeof STATUS;

const STATUS = {
  /** The question is malformed. */
  invalid_request: 400,
  /** The caller does not show a publishable key of this project. */
  not_allowed: 401,
  /** No account, or its session is over. */
  sign_in_required: 401,
  /** The session is over or began too long ago for something that cannot be undone. */
  recent_sign_in_required: 401,
  /** Signed in without an account of their own. */
  guest: 403,
  /** The person has not agreed to the current wording. */
  consent_required: 403,
  /** An account without the role this takes. */
  forbidden: 403,
  method_not_allowed: 405,
  /** The account still has a role in the team. */
  active_role: 409,
  /** The person has not collected this fact. */
  not_collected: 409,
  /** There is no valid sheet for this fact. */
  no_sheet: 409,
  no_questions_left: 409,
  /** The same question is being answered right now. */
  still_running: 409,
  /** Answered and fetched again once already. */
  already_answered: 409,
  /** The state has moved on. */
  conflict: 409,
  /** Farther than a walk. */
  too_far: 422,
  /** The provider knows no way between the two points. */
  no_route: 422,
  /** Not a JPEG, whatever the file claims. */
  not_a_jpeg: 422,
  /** The picture lies on its side and only a note says so. */
  rotated_picture: 422,
  /** Nothing was uploaded, or not the file that was announced. */
  wrong_file: 422,
  /** More bytes than a picture of this size needs. */
  file_too_large: 422,
  /** Too large, too small or not the proportions of the other size. */
  wrong_dimensions: 422,
  /** Asked too often, by this function's or the provider's count. */
  limit_reached: 429,
  /** The provider does not answer, or not with anything usable. */
  upstream_down: 502,
  /** `ORS_API_KEY` is missing or refused. */
  not_configured: 503,
  /** Switched off, out of budget or refused by the provider. Affects everybody. */
  paused: 503,
} as const;

/** The only error the functions throw. It carries no cause on purpose. */
export class Refusal extends Error {
  readonly code: RefusalCode;

  /** Seconds until asking again makes sense, with `limit_reached`. */
  readonly retryAfter: number | undefined;

  constructor(code: RefusalCode, retryAfter?: number) {
    super(code);
    this.code = code;
    this.retryAfter = retryAfter;
  }
}

/** Points and search texts come nowhere near this. */
const MAX_QUESTION_BYTES = 2048;

/**
 * Wraps `answer` into a request handler. It gets the request as well, for its
 * headers; the body has been read by then. A `Response` it returns is sent as it is.
 *
 * There are deliberately no CORS headers, because the app is no browser. That
 * is no protection to rely on: the gateway of the local stack adds its own.
 */
export function handlerFor(
  setup: FunctionSetup,
  answer: (question: Record<string, unknown>, request: Request) => Promise<unknown>,
  { maxBytes = MAX_QUESTION_BYTES }: { maxBytes?: number } = {},
): (request: Request) => Promise<Response> {
  return async (request) => {
    try {
      if (request.method !== 'POST') {
        throw new Refusal('method_not_allowed');
      }
      if (!publishableKeys(setup.env).has(request.headers.get('apikey') ?? '')) {
        throw new Refusal('not_allowed');
      }
      const result = await answer(await readQuestion(request, maxBytes), request);
      return result instanceof Response ? result : reply(result, 200);
    } catch (error) {
      // Anything unexpected looks like provider trouble. Its message could hold
      // a position or a search text, so it goes nowhere.
      const { code, retryAfter } = error instanceof Refusal
        ? error
        : new Refusal('upstream_down');
      return reply({ error: code, retryAfter }, STATUS[code]);
    }
  };
}

export function reply(body: unknown, status: number): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } });
}

async function readQuestion(request: Request, maxBytes: number): Promise<Record<string, unknown>> {
  const text = await readText(request.body, maxBytes);
  try {
    if (text !== null) {
      return record(JSON.parse(text));
    }
  } catch {
    // Falls through.
  }
  throw new Refusal('invalid_request');
}

/** Reads at most `limit` bytes; `null` if there is more. */
export async function readText(
  body: ReadableStream<Uint8Array> | null,
  limit: number,
): Promise<string | null> {
  if (body === null) {
    return '';
  }
  const reader = body.getReader();
  const decoder = new TextDecoder();
  let text = '';
  let size = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) {
      return text + decoder.decode();
    }
    size += value.byteLength;
    if (size > limit) {
      await reader.cancel();
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
}

/** `value` as an object, refused if it is anything else. */
export function record(value: unknown): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    throw new Refusal('invalid_request');
  }
  return value as Record<string, unknown>;
}

/** Refuses fields nobody asked for. */
export function onlyFields(value: Record<string, unknown>, allowed: string[]): void {
  if (Object.keys(value).some((key) => !allowed.includes(key))) {
    throw new Refusal('invalid_request');
  }
}

/**
 * The keys an app of this project carries. `verify_jwt` cannot check them,
 * because the new publishable keys are no JWTs:
 * https://supabase.com/docs/guides/functions/auth-headers
 *
 * They are public. This keeps out strangers who found the address, not someone
 * who takes the app apart.
 */
function publishableKeys(env: FunctionSetup['env']): Set<string> {
  const keys = new Set<string>();
  const old = env('SUPABASE_ANON_KEY');
  if (old) {
    keys.add(old);
  }
  try {
    for (const key of Object.values(record(JSON.parse(env('SUPABASE_PUBLISHABLE_KEYS') ?? '{}')))) {
      if (typeof key === 'string' && key !== '') {
        keys.add(key);
      }
    }
  } catch {
    // No readable list: only the old key counts, or none.
  }
  return keys;
}
