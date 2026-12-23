/**
 * openrouteservice by HeiGIT, the only host the functions talk to.
 *
 * The old address api.openrouteservice.org is switched off (410 since November
 * 2026): https://ask.openrouteservice.org/t/7912
 */

import { type FunctionSetup, readText, Refusal } from './http.ts';

const HOST = 'https://api.heigit.org';

/** A ten kilometre walk is some ten kilobytes. */
const MAX_ANSWER_BYTES = 2 * 1024 * 1024;

const MINUTE = 60_000;

/** The daily quota is used up. When it starts again is not documented. */
const PAUSE_WHEN_USED_UP = 15 * MINUTE;

export class Provider {
  readonly #setup: FunctionSetup;
  readonly #perMinute: number;
  readonly #timeout: number;

  /** When the questions of the last sixty seconds went out, oldest first. */
  #asked: number[] = [];
  #pausedUntil = 0;

  /**
   * `perMinute` stays below the provider's limit. It counts everybody together
   * and nobody in particular, and only within one running instance of the
   * function: a brake, no lock.
   */
  constructor(setup: FunctionSetup, limits: { perMinute: number; timeout: number }) {
    this.#setup = setup;
    this.#perMinute = limits.perMinute;
    this.#timeout = limits.timeout;
  }

  /**
   * Asks `path` and gives back status and JSON, for 200 and for what the
   * provider says about the question itself (400, 404). Everything else is a
   * [Refusal].
   *
   * Only the given headers and the key go out: no address, no session and no
   * name of the caller.
   */
  async ask(
    path: string,
    init: { method: string; headers: Record<string, string>; body?: string },
  ): Promise<{ status: number; body: unknown }> {
    // Read each time, so a new secret works without a new deployment.
    const key = this.#setup.env('ORS_API_KEY')?.trim();
    if (!key) {
      throw new Refusal('not_configured');
    }
    this.#count();
    let status: number;
    let text: string | null;
    try {
      const response = await this.#setup.fetch(HOST + path, {
        ...init,
        headers: { ...init.headers, authorization: key },
        // The key belongs to this host and to none it points to.
        redirect: 'manual',
        signal: AbortSignal.timeout(this.#timeout),
      });
      status = response.status;
      text = await readText(response.body, MAX_ANSWER_BYTES);
    } catch {
      throw new Refusal('upstream_down');
    }
    if (status === 429) {
      this.#pause(MINUTE);
    }
    if (status === 403 && /quota|rate limit/i.test(text ?? '')) {
      this.#pause(PAUSE_WHEN_USED_UP);
    }
    if (status === 401 || status === 403) {
      throw new Refusal('not_configured');
    }
    if (text === null || ![200, 400, 404].includes(status)) {
      throw new Refusal('upstream_down');
    }
    try {
      return { status, body: JSON.parse(text) };
    } catch {
      throw new Refusal('upstream_down');
    }
  }

  #count(): void {
    const now = this.#setup.now();
    if (now < this.#pausedUntil) {
      throw limitReached(this.#pausedUntil - now);
    }
    this.#asked = this.#asked.filter((then) => now - then < MINUTE);
    if (this.#asked.length >= this.#perMinute) {
      throw limitReached(this.#asked[0] + MINUTE - now);
    }
    this.#asked.push(now);
  }

  #pause(duration: number): never {
    this.#pausedUntil = this.#setup.now() + duration;
    throw limitReached(duration);
  }
}

function limitReached(milliseconds: number): Refusal {
  return new Refusal('limit_reached', Math.ceil(milliseconds / 1000));
}
