import { type FunctionSetup, handlerFor, readText, Refusal } from '../_shared/http.ts';
import { type AnswerModel, ModelFailure } from './answer_model.ts';
import { MAX_REQUEST_BYTES, type PlaceQuestion, readPlaceQuestion } from './place_question.ts';
import type { FinishedAttempt, QuestionLedger } from './question_ledger.ts';
import { supportedAnswer } from './supported_answer.ts';

export interface AskPlaceSetup extends FunctionSetup {
  ledger: QuestionLedger;
  /** Read each time, so a new secret works without a new deployment. */
  model: () => AnswerModel | null;
  /** Keeps the instance alive for the booking if the phone hangs up. */
  background: (work: Promise<unknown>) => void;
}

const SIGN_IN_TIMEOUT = 5_000;
const MAX_ACCOUNT_BYTES = 64 * 1024;

/**
 * Answers a question about a place from our own reviewed texts.
 *
 * Question and answer are neither stored nor logged. The ledger only learns
 * that somebody asked and how it ended.
 */
export function askPlaceHandler(setup: AskPlaceSetup): (request: Request) => Promise<Response> {
  return handlerFor(setup, async (body, request) => {
    const question = readPlaceQuestion(body);
    const person = await personOf(setup, request);
    const model = setup.model();
    if (model === null) {
      throw new Refusal('paused');
    }
    const work = answerFor(setup.ledger, model, person, question);
    setup.background(work.catch(() => undefined));
    return await work;
  }, { maxBytes: MAX_REQUEST_BYTES });
}

async function answerFor(
  ledger: QuestionLedger,
  model: AnswerModel,
  person: string,
  { factId, language, question, previous, operation }: PlaceQuestion,
): Promise<unknown> {
  const { attempt, documents, ...limits } = await ledger.begin({ person, factId, language, operation });
  const finish = (
    outcome: FinishedAttempt['outcome'],
    inputTokens: number | null = null,
    outputTokens: number | null = null,
  ) => book(ledger, { operation, attempt, outcome, inputTokens, outputTokens });

  // From here on a question is reserved: every way out has to close it.
  if (documents.length === 0) {
    await finish('failed');
    throw new Refusal('upstream_down');
  }
  let answer;
  let supported;
  try {
    answer = await model.answer({ ...limits, documents, question, previous, language });
    supported = supportedAnswer(answer.blocks, documents, language);
  } catch (error) {
    const trouble = error instanceof ModelFailure ? error.trouble : 'unknown';
    await finish(trouble);
    throw new Refusal(trouble === 'blocked' ? 'paused' : 'upstream_down');
  }
  const status = await finish(
    supported === null ? 'unanswered' : 'answered',
    answer.inputTokens,
    answer.outputTokens,
  );
  return supported === null ? { outcome: 'unanswered', status } : { outcome: 'answered', ...supported, status };
}

/**
 * Twice at most. If it does not work the reservation runs out by itself, and
 * the person gets the answer all the same. `null`: the app asks for the status.
 */
async function book(ledger: QuestionLedger, attempt: FinishedAttempt): Promise<unknown> {
  for (let left = 2; left > 0; left--) {
    try {
      return await ledger.finish(attempt);
    } catch {
      // Once more, or never.
    }
  }
  return null;
}

/**
 * Asks the sign-in service whom the token belongs to. It knows about closed
 * accounts and signed-out sessions, which the signature alone does not tell.
 */
async function personOf(setup: FunctionSetup, request: Request): Promise<string> {
  const apikey = request.headers.get('apikey') ?? '';
  const token = /^Bearer (\S+)$/i.exec(request.headers.get('authorization') ?? '')?.[1];
  if (token === undefined || token === apikey) {
    throw new Refusal('sign_in_required');
  }
  const address = setup.env('SUPABASE_URL')?.replace(/\/+$/, '');
  if (!address) {
    throw new Refusal('not_configured');
  }
  let status: number;
  let account: { id?: unknown; is_anonymous?: unknown } | null;
  try {
    const answer = await setup.fetch(`${address}/auth/v1/user`, {
      method: 'GET',
      headers: { apikey, authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(SIGN_IN_TIMEOUT),
    });
    status = answer.status;
    account = JSON.parse(await readText(answer.body, MAX_ACCOUNT_BYTES) ?? '');
  } catch {
    throw new Refusal('upstream_down');
  }
  if ([401, 403, 404].includes(status)) {
    throw new Refusal('sign_in_required');
  }
  if (status !== 200) {
    throw new Refusal('upstream_down');
  }
  if (typeof account?.id !== 'string' || account.id === '' || account.is_anonymous === true) {
    throw new Refusal('sign_in_required');
  }
  return account.id;
}
