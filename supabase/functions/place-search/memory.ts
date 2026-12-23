/**
 * Answers for a while, in the memory of the running instance only.
 *
 * Nothing runs between two requests, so nothing is removed then either:
 * [sweep] belongs at the start of every request. An instance without requests
 * keeps its last answers until the platform ends it.
 */
export class Memory<T> {
  readonly #now: () => number;
  readonly #limits: { lifetime: number; size: number };

  /** Oldest first: [set] always appends. */
  readonly #entries = new Map<string, { value: T; until: number }>();

  constructor(now: () => number, limits: { lifetime: number; size: number }) {
    this.#now = now;
    this.#limits = limits;
  }

  get size(): number {
    return this.#entries.size;
  }

  sweep(): void {
    for (const [key, { until }] of this.#entries) {
      if (this.#now() < until) {
        return;
      }
      this.#entries.delete(key);
    }
  }

  get(key: string): T | undefined {
    this.sweep();
    return this.#entries.get(key)?.value;
  }

  set(key: string, value: T): void {
    this.sweep();
    this.#entries.delete(key);
    this.#entries.set(key, { value, until: this.#now() + this.#limits.lifetime });
    if (this.#entries.size > this.#limits.size) {
      this.#entries.delete(this.#entries.keys().next().value as string);
    }
  }
}
