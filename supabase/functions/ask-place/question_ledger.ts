/** Who may ask, what is reserved and what is charged. The database decides all of it. */

import { type FunctionSetup, readText, Refusal, type RefusalCode } from '../_shared/http.ts';
import type { ModelTrouble, SourceDocument } from './answer_model.ts';

export interface Subject {
  person: string;
  factId: number;
  language: string;
  operation: string;
}

export interface Admission {
  /** An operation can be tried again. A late result must not close the newer attempt. */
  attempt: number;
  model: string;
  maxOutputTokens: number;
  documents: SourceDocument[];
}

export interface FinishedAttempt {
  operation: string;
  attempt: number;
  outcome: 'answered' | 'unanswered' | ModelTrouble;
  /** `null`: not reported, the maximum is booked. */
  inputTokens: number | null;
  outputTokens: number | null;
}

/** Neither method ever gets to see a question or an answer. */
export interface QuestionLedger {
  /** Reserves a question and the maximum price, or throws a `Refusal`. */
  begin(subject: Subject): Promise<Admission>;
  /** Closes the attempt and gives back what the person has left, as the app reads it. */
  finish(attempt: FinishedAttempt): Promise<unknown>;
}

const BEGIN_TIMEOUT = 5_000;

/** Tried twice, and the function has 35 seconds altogether. */
const FINISH_TIMEOUT = 2_500;

/** Sheet and fact have at most 16,000 code points together. */
const MAX_ANSWER_BYTES = 256 * 1024;

const STATES: Record<string, RefusalCode> = {
  paused: 'paused',
  'no sheet': 'no_sheet',
  'fact not collected': 'not_collected',
  'consent required': 'consent_required',
  'still running': 'still_running',
  'already answered': 'already_answered',
  'no questions left': 'no_questions_left',
};

type Fields = Record<string, unknown>;

export class SupabaseLedger implements QuestionLedger {
  readonly #setup: FunctionSetup;

  constructor(setup: FunctionSetup) {
    this.#setup = setup;
  }

  async begin(subject: Subject): Promise<Admission> {
    const { attempt, model, max_output_tokens, documents } = fieldsOf(
      await this.#call('begin_place_question', {
        p_user: subject.person,
        p_fact_id: subject.factId,
        p_language: subject.language,
        p_operation: subject.operation,
      }, BEGIN_TIMEOUT),
    );
    if (!isCount(attempt) || !isCount(max_output_tokens) || typeof model !== 'string' || model === '') {
      throw new Refusal('upstream_down');
    }
    return {
      attempt,
      model,
      maxOutputTokens: max_output_tokens,
      documents: Array.isArray(documents) ? documents.map(documentOf).filter((document) => document !== null) : [],
    };
  }

  finish(attempt: FinishedAttempt): Promise<unknown> {
    return this.#call('finish_place_question', {
      p_operation: attempt.operation,
      p_attempt: attempt.attempt,
      p_outcome: attempt.outcome,
      p_input_tokens: attempt.inputTokens,
      p_output_tokens: attempt.outputTokens,
    }, FINISH_TIMEOUT);
  }

  async #call(name: string, parameters: Fields, timeout: number): Promise<unknown> {
    const address = this.#setup.env('SUPABASE_URL')?.replace(/\/+$/, '');
    const key = secretKey(this.#setup.env);
    if (!address || key === null) {
      throw new Refusal('not_configured');
    }
    let ok: boolean;
    let body: unknown;
    try {
      const answer = await this.#setup.fetch(`${address}/rest/v1/rpc/${name}`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          apikey: key,
          // The new keys are no JWTs and belong into `apikey` alone.
          ...(key.startsWith('sb_') ? {} : { authorization: `Bearer ${key}` }),
        },
        body: JSON.stringify(parameters),
        signal: AbortSignal.timeout(timeout),
      });
      ok = answer.ok;
      body = JSON.parse(await readText(answer.body, MAX_ANSWER_BYTES) ?? '');
    } catch {
      throw new Refusal('upstream_down');
    }
    if (!ok) {
      throw this.#refusalOf(fieldsOf(body));
    }
    return body;
  }

  #refusalOf({ code, message, details }: Fields): Refusal {
    const words = typeof message === 'string' ? message : '';
    switch (code) {
      case '55000':
        return new Refusal(STATES[words] ?? 'upstream_down');
      case '42501':
        return new Refusal(words.startsWith('permission denied') ? 'not_configured' : 'sign_in_required');
      case '22023':
        return new Refusal('invalid_request');
      case '54000': {
        const seconds = Math.ceil((Date.parse(String(details)) - this.#setup.now()) / 1000);
        return new Refusal('limit_reached', seconds > 0 ? seconds : undefined);
      }
      case 'PGRST202':
        return new Refusal('not_configured');
      default:
        return new Refusal('upstream_down');
    }
  }
}

/** May call the two functions the app must never reach. */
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

function documentOf(value: unknown): SourceDocument | null {
  const { kind, heading, text, language, source_name, source_url } = fieldsOf(value);
  if (
    (kind !== 'fact' && kind !== 'sheet') || typeof heading !== 'string' || heading === '' ||
    typeof text !== 'string' || text.trim() === '' || typeof language !== 'string'
  ) {
    return null;
  }
  return {
    kind,
    heading,
    text,
    language,
    sourceName: typeof source_name === 'string' && source_name !== '' ? source_name : null,
    sourceUrl: typeof source_url === 'string' && /^https:\/\/\S+$/.test(source_url) ? source_url : null,
  };
}

function isCount(value: unknown): value is number {
  return Number.isSafeInteger(value) && (value as number) > 0;
}

function fieldsOf(value: unknown): Fields {
  return typeof value === 'object' && value !== null ? value as Fields : {};
}
