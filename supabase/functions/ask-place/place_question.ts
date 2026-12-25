/** What the app may send, checked before anything else happens. */

import { onlyFields, record, Refusal } from '../_shared/http.ts';
import type { PreviousPair } from './answer_model.ts';
import { MAX_ANSWER_CODE_POINTS } from './supported_answer.ts';

export interface PlaceQuestion {
  factId: number;
  language: string;
  question: string;
  previous: PreviousPair | null;
  operation: string;
}

/** 300 emoji, the same again and 1,200 more as the answer before take 7,200 bytes. */
export const MAX_REQUEST_BYTES = 8192;

const MIN_QUESTION_CODE_POINTS = 3;
const MAX_QUESTION_CODE_POINTS = 300;
const LANGUAGES = ['de', 'en'];
const UUID = /^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;

export function readPlaceQuestion(body: Record<string, unknown>): PlaceQuestion {
  onlyFields(body, ['fact_id', 'language', 'question', 'previous', 'operation_id']);
  const { fact_id, language, operation_id } = body;
  if (
    !Number.isSafeInteger(fact_id) || (fact_id as number) <= 0 ||
    typeof language !== 'string' || !LANGUAGES.includes(language) ||
    typeof operation_id !== 'string' || !UUID.test(operation_id)
  ) {
    throw new Refusal('invalid_request');
  }
  return {
    factId: fact_id as number,
    language,
    question: textOf(body.question, MIN_QUESTION_CODE_POINTS, MAX_QUESTION_CODE_POINTS),
    previous: body.previous === undefined ? null : previousOf(record(body.previous)),
    operation: operation_id.toLowerCase(),
  };
}

function previousOf(pair: Record<string, unknown>): PreviousPair {
  onlyFields(pair, ['question', 'answer']);
  return {
    question: textOf(pair.question, 1, MAX_QUESTION_CODE_POINTS),
    answer: textOf(pair.answer, 1, MAX_ANSWER_CODE_POINTS),
  };
}

/** Counts code points like the database and the app do. */
function textOf(value: unknown, min: number, max: number): string {
  // Half a character is valid JSON, but the provider would refuse the whole
  // request, and a refusal pauses the feature for everybody (E-490).
  if (typeof value !== 'string' || !value.isWellFormed()) {
    throw new Refusal('invalid_request');
  }
  const text = value
    .replace(/\s+/gu, ' ')
    .replace(/(?<!\p{Extended_Pictographic}\p{M}*|\p{Emoji_Modifier})\u200d|\u200d(?!\p{Extended_Pictographic})/gu, '')
    .replace(/(?![\u200d\ufe0f])[\p{Cc}\p{Cf}\p{Co}\p{Cn}\p{Default_Ignorable_Code_Point}]/gu, '')
    .trim();
  const length = [...text].length;
  if (length < min || length > max || !/[^\s\ufe0f]/u.test(text)) {
    throw new Refusal('invalid_request');
  }
  return text;
}
