import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { readPlaceQuestion } from '../ask-place/place_question.ts';
import { Refusal } from '../_shared/http.ts';

// The app cleans a question before it counts and sends it. Both read this file,
// so the counter below the field never promises what the function refuses.
const EXAMPLES: { what: string; raw: string; clean: string }[] = JSON.parse(
  readFileSync(
    join(
      dirname(fileURLToPath(import.meta.url)),
      '../../../test/features/place_questions/domain/place_question_examples.json',
    ),
    'utf8',
  ),
);

for (const { what, raw, clean } of EXAMPLES) {
  test(`cleans like the app: ${what}`, () => {
    const read = () =>
      readPlaceQuestion({
        fact_id: 7,
        language: 'de',
        question: raw,
        operation_id: '0b9a8c1e-3f55-4a57-8f0e-2a4d5c6b7e8f',
      }).question;
    if (clean === '') {
      assert.throws(read, Refusal);
    } else {
      assert.equal(read(), clean);
    }
  });
}
