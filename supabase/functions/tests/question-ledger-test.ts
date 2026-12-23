import assert from 'node:assert/strict';
import { test } from 'node:test';

import { SupabaseLedger } from '../ask-place/question_ledger.ts';
import { Refusal } from '../_shared/http.ts';
import { FakeProvider } from './support.ts';

const NOW = Date.parse('2026-12-23T12:00:00Z');
const OPERATION = '0b9a8c1e-3f55-4a57-8f0e-2a4d5c6b7e8f';
const SUBJECT = { person: '6f1c2a52-6f0d-4c1e-9b54-0d8a3c1b7e10', factId: 7, language: 'de', operation: OPERATION };

const ADMITTED = {
  attempt: 1,
  model: 'claude-haiku-5-5',
  max_output_tokens: 1500,
  documents: [
    { kind: 'fact', heading: 'Der Turm', text: 'Text.', language: 'de', source_name: null, source_url: null },
    { kind: 'sheet', heading: 'Bau', text: 'Mehr.', language: 'de', source_name: 'Archiv', source_url: 'https://example.org/a' },
  ],
};

function ledger(database: FakeProvider, env: Record<string, string | undefined> = {}): SupabaseLedger {
  const variables: Record<string, string | undefined> = {
    SUPABASE_URL: 'https://project.example.org/',
    SUPABASE_SECRET_KEYS: JSON.stringify({ default: 'sb_secret_test' }),
    ...env,
  };
  return new SupabaseLedger({ env: (name) => variables[name], fetch: database.fetch, now: () => NOW });
}

async function refusalOf(work: Promise<unknown>): Promise<Refusal> {
  try {
    await work;
  } catch (error) {
    assert.ok(error instanceof Refusal);
    return error;
  }
  throw new assert.AssertionError({ message: 'no refusal' });
}

test('begins with the person from the token and reads the documents', async () => {
  const database = FakeProvider.json(ADMITTED);
  assert.deepEqual(await ledger(database).begin(SUBJECT), {
    attempt: 1,
    model: 'claude-haiku-5-5',
    maxOutputTokens: 1500,
    documents: [
      { kind: 'fact', heading: 'Der Turm', text: 'Text.', language: 'de', sourceName: null, sourceUrl: null },
      { kind: 'sheet', heading: 'Bau', text: 'Mehr.', language: 'de', sourceName: 'Archiv', sourceUrl: 'https://example.org/a' },
    ],
  });
  const [request] = database.requests;
  assert.equal(request.url, 'https://project.example.org/rest/v1/rpc/begin_place_question');
  assert.equal(request.method, 'POST');
  assert.equal(request.headers.apikey, 'sb_secret_test');
  assert.equal(request.headers.authorization, undefined);
  assert.deepEqual(JSON.parse(request.body!), {
    p_user: SUBJECT.person,
    p_fact_id: 7,
    p_language: 'de',
    p_operation: OPERATION,
  });
});

test('the old service key is a JWT and goes along as one', async () => {
  const database = FakeProvider.json(ADMITTED);
  await ledger(database, { SUPABASE_SECRET_KEYS: undefined, SUPABASE_SERVICE_ROLE_KEY: 'old.jwt.key' }).begin(SUBJECT);
  assert.equal(database.requests[0].headers.apikey, 'old.jwt.key');
  assert.equal(database.requests[0].headers.authorization, 'Bearer old.jwt.key');
});

test('only https links are passed on as a source', async () => {
  for (const url of ['http://example.org', 'javascript:alert(1)', 'tel:110', 'no link', 7]) {
    const database = FakeProvider.json({
      ...ADMITTED,
      documents: [{ ...ADMITTED.documents[1], source_url: url }],
    });
    assert.equal((await ledger(database).begin(SUBJECT)).documents[0].sourceUrl, null);
  }
});

test('every refusal of the database has its code', async () => {
  const refusals: [Record<string, unknown>, string][] = [
    [{ code: '42501', message: 'account closed' }, 'sign_in_required'],
    [{ code: '55000', message: 'paused' }, 'paused'],
    [{ code: '55000', message: 'no sheet' }, 'no_sheet'],
    [{ code: '55000', message: 'fact not collected' }, 'not_collected'],
    [{ code: '55000', message: 'consent required' }, 'consent_required'],
    [{ code: '55000', message: 'still running' }, 'still_running'],
    [{ code: '55000', message: 'already answered' }, 'already_answered'],
    [{ code: '55000', message: 'no questions left' }, 'no_questions_left'],
    [{ code: '22023', message: 'unknown operation' }, 'invalid_request'],
    [{ code: '54000', message: 'too many', details: '2026-12-23T12:01:30Z' }, 'limit_reached'],
    // The migration is missing, or the key may not call the function.
    [{ code: 'PGRST202', message: 'Could not find the function' }, 'not_configured'],
    [{ code: '42501', message: 'permission denied for function begin_place_question' }, 'not_configured'],
    [{ code: '55000', message: 'something new' }, 'upstream_down'],
    [{ code: 'XX000' }, 'upstream_down'],
  ];
  for (const [body, code] of refusals) {
    const refusal = await refusalOf(ledger(FakeProvider.json(body, 400)).begin(SUBJECT));
    assert.equal(refusal.code, code, JSON.stringify(body));
    assert.equal(refusal.retryAfter, code === 'limit_reached' ? 90 : undefined);
  }
});

test('a limit without a readable time is still a limit', async () => {
  for (const details of [undefined, null, 'soon', '2020-01-01T00:00:00Z']) {
    const refusal = await refusalOf(ledger(FakeProvider.json({ code: '54000', details }, 400)).begin(SUBJECT));
    assert.equal(refusal.code, 'limit_reached');
    assert.equal(refusal.retryAfter, undefined);
  }
});

test('an unusable answer of the database is trouble, not an admission', async () => {
  const bodies: unknown[] = [null, [], {}, { ...ADMITTED, attempt: 0 }, { ...ADMITTED, model: '' },
    { ...ADMITTED, max_output_tokens: '1500' }];
  for (const body of bodies) {
    assert.equal((await refusalOf(ledger(FakeProvider.json(body)).begin(SUBJECT))).code, 'upstream_down');
  }
  for (const answer of [() => new Response('<html>'), () => Promise.reject(new Error('gone'))]) {
    assert.equal((await refusalOf(ledger(new FakeProvider(answer)).begin(SUBJECT))).code, 'upstream_down');
  }
});

test('an unreadable document is left out as a whole, so its text supports nothing', async () => {
  const database = FakeProvider.json({
    ...ADMITTED,
    documents: [{ kind: 'comment', heading: '', text: 'x', language: 'de' }, { kind: 'sheet', text: 7 }, null, ADMITTED.documents[0]],
  });
  assert.deepEqual((await ledger(database).begin(SUBJECT)).documents.map((document) => document.heading), ['Der Turm']);
});

test('without address or key it says so', async () => {
  for (const env of [
    { SUPABASE_URL: undefined },
    { SUPABASE_SECRET_KEYS: undefined },
    { SUPABASE_SECRET_KEYS: 'no json' },
  ]) {
    const database = FakeProvider.json(ADMITTED);
    assert.equal((await refusalOf(ledger(database, env).begin(SUBJECT))).code, 'not_configured');
    assert.equal(database.requests.length, 0);
  }
});

test('finish closes exactly this attempt and gives back what is left', async () => {
  const database = FakeProvider.json({ free_left: 4 });
  const status = await ledger(database).finish({
    operation: OPERATION,
    attempt: 2,
    outcome: 'answered',
    inputTokens: 900,
    outputTokens: null,
  });
  assert.deepEqual(status, { free_left: 4 });
  assert.equal(database.requests[0].url, 'https://project.example.org/rest/v1/rpc/finish_place_question');
  assert.deepEqual(JSON.parse(database.requests[0].body!), {
    p_operation: OPERATION,
    p_attempt: 2,
    p_outcome: 'answered',
    p_input_tokens: 900,
    p_output_tokens: null,
  });
});

test('every call carries a time limit', async () => {
  const signals: (AbortSignal | null | undefined)[] = [];
  const database = new FakeProvider((signal) => {
    signals.push(signal);
    return Response.json(ADMITTED);
  });
  await ledger(database).begin(SUBJECT);
  assert.ok(signals[0] instanceof AbortSignal);
});
