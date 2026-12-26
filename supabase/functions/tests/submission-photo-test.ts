import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { test } from 'node:test';

import { submissionPhotoHandler } from '../submission-photo/submission_photo.ts';
import { exif, jpeg } from './jpeg_files.ts';
import { APP_KEY, FakeProvider, setup } from './support.ts';

const ID = '7d0f0a52-0000-4000-8000-000000000002';
const TOKEN = 'token-of-the-person';
const SECRET = 'sb_secret_test';
const CLEAN = jpeg({ width: 1600, height: 1200 });
const CONFIRM = { action: 'confirm', media_id: ID };
const NOTHING = { 'submission-photos': [], 'story-photos': [] };

const sha = (bytes: Uint8Array) => createHash('sha256').update(bytes).digest('hex');

/** Database and storage of the project, with `file` in the inbox. */
function project({ file = CLEAN, announced = {}, states = [], refuse, due = NOTHING }: {
  file?: Uint8Array | null;
  announced?: Record<string, unknown>;
  states?: string[];
  refuse?: Record<string, { code: string; message: string }>;
  due?: Record<string, string[]>;
} = {}) {
  const left = [...states];
  const provider: FakeProvider = new FakeProvider(() => {
    const { url, method } = provider.requests.at(-1)!;
    const name = url.split('/').at(-1)!;
    if (refuse?.[name]) {
      return Response.json(refuse[name], { status: 400 });
    }
    if (method === 'GET') {
      return file === null
        ? Response.json({ statusCode: '404', error: 'not_found', message: 'Object not found' }, { status: 400 })
        : new Response(new Uint8Array(file));
    }
    if (name === 'photo_to_check') {
      const state = left.shift() ?? 'reserved';
      return Response.json(state !== 'reserved' ? { state } : { state, path: `${ID}.jpg`, byte_size: file?.length, sha256: sha(file ?? CLEAN), ...announced });
    }
    return Response.json({ finish_photo_check: 'uploaded', due_photo_files: due }[name] ?? {});
  });
  const { ask } = setup(submissionPhotoHandler, provider, {
    SUPABASE_URL: 'http://project.test',
    SUPABASE_SECRET_KEYS: JSON.stringify({ default: SECRET }),
  });
  return {
    ask: (body: unknown, headers: Record<string, string> = { authorization: `Bearer ${TOKEN}` }) => ask(body, headers),
    requests: provider.requests,
    paths: () => provider.requests.map(({ method, url }) => `${method} ${new URL(url).pathname}`),
  };
}

test('asks as the person, reads the inbox, stores the clean file, then finishes', async () => {
  const { ask, requests, paths } = project();
  const answer = await ask(CONFIRM);
  assert.equal(answer.status, 200);
  assert.deepEqual(await answer.json(), { media_id: ID, state: 'uploaded' });
  assert.deepEqual(paths(), [
    'POST /rest/v1/rpc/photo_to_check',
    `GET /storage/v1/object/submission-photos/${ID}.jpg`,
    `POST /storage/v1/object/story-photos/${ID}.jpg`,
    'POST /rest/v1/rpc/finish_photo_check',
    'POST /rest/v1/rpc/due_photo_files',
  ]);
  assert.equal(requests[0].headers.authorization, `Bearer ${TOKEN}`);
  assert.equal(requests[0].headers.apikey, APP_KEY);
  for (const request of requests.slice(1)) {
    assert.equal(request.headers.apikey, SECRET);
    assert.equal(request.headers.authorization, undefined);
  }
  assert.equal(requests[2].headers['cache-control'], 'private, max-age=3600');
  assert.deepEqual(JSON.parse(requests[3].body!), {
    p_media_id: ID,
    p_measured: { byte_size: CLEAN.length, width: 1600, height: 1200, sha256: sha(CLEAN) },
  });
});

test('D4: the position is gone from what is stored', async () => {
  const file = jpeg({ width: 1600, height: 1200, extras: [exif({ orientation: 1, more: 'GPS' })] });
  const { ask, requests } = project({ file });
  assert.equal((await ask(CONFIRM)).status, 200);
  assert.deepEqual(Buffer.from(requests[2].body as unknown as Uint8Array), Buffer.from(CLEAN));
});

test('D4: a bad file is refused, never stored, and leaves the inbox', async () => {
  const cases: [string, Uint8Array, Record<string, unknown>?][] = [
    ['not_a_jpeg', Buffer.from('\x89PNG\r\n\x1a\n', 'latin1')],
    ['not_a_jpeg', Buffer.from('<svg onload="x"/>')],
    ['rotated_picture', jpeg({ width: 1600, height: 1200, extras: [exif({ orientation: 6 })] })],
    ['wrong_dimensions', jpeg({ width: 1601, height: 1200 })],
    ['wrong_dimensions', jpeg({ width: 65535, height: 65535 })],
    ['wrong_dimensions', jpeg({ width: 1600, height: 599 })],
    ['wrong_file', CLEAN, { sha256: 'a'.repeat(64) }],
    ['wrong_file', CLEAN, { byte_size: CLEAN.length + 1 }],
  ];
  for (const [code, file, announced] of cases) {
    const { ask, requests, paths } = project({ file, announced });
    const answer = await ask(CONFIRM);
    assert.equal((await answer.json()).error, code);
    assert.deepEqual(paths().slice(2), ['DELETE /storage/v1/object/submission-photos', 'POST /rest/v1/rpc/due_photo_files']);
    assert.deepEqual(JSON.parse(requests[2].body!), { prefixes: [`${ID}.jpg`] });
  }
});

test('nothing in the inbox is a refusal, unless somebody else just finished', async () => {
  const missing = project({ file: null });
  assert.deepEqual(await (await missing.ask(CONFIRM)).json(), { error: 'wrong_file' });
  const second = project({ file: null, states: ['reserved', 'uploaded'] });
  assert.deepEqual(await (await second.ask(CONFIRM)).json(), { media_id: ID, state: 'uploaded' });
});

test('a photo already checked is not checked again', async () => {
  const { ask, paths } = project({ states: ['published'] });
  assert.deepEqual(await (await ask(CONFIRM)).json(), { media_id: ID, state: 'published' });
  assert.deepEqual(paths(), ['POST /rest/v1/rpc/photo_to_check', 'POST /rest/v1/rpc/due_photo_files']);
});

test('D1: whose photo it is decides the database, and no file is touched without it', async () => {
  for (const [code, message, status] of [
    ['42501', 'photo not accessible', 403],
    ['42501', 'permission denied for function photo_to_check', 401],
    ['40001', 'photo reservation expired', 409],
    ['22P02', 'invalid input syntax for type uuid', 400],
  ] as const) {
    const { ask, paths } = project({ refuse: { photo_to_check: { code, message } } });
    assert.equal((await ask(CONFIRM)).status, status);
    assert.equal(paths().some((path) => path.includes('/storage/')), false);
  }
  const { ask, requests } = project();
  assert.equal((await ask(CONFIRM, {})).status, 401);
  assert.equal((await ask({ ...CONFIRM, path: 'other.jpg' })).status, 400);
  assert.equal((await ask({ action: 'delete', media_id: ID })).status, 400);
  assert.equal(requests.some(({ url }) => url.includes('/storage/')), false);
});

test('D5: without an answer from the storage or the database nothing is confirmed', async () => {
  const { ask, paths } = project({ refuse: { finish_photo_check: { code: '22023', message: 'checked file required' } } });
  assert.equal((await ask(CONFIRM)).status, 502);
  assert.equal(paths().some((path) => path.startsWith('DELETE')), false, 'the inbox file stays for the next try');
});

test('D6: the sweep deletes what is due in both buckets and needs no account', async () => {
  const { ask, requests } = project({ due: { 'submission-photos': ['a.jpg'], 'story-photos': ['b.jpg', 'c.jpg'] } });
  const answer = await ask({ action: 'sweep' }, {});
  assert.deepEqual(await answer.json(), { deleted: 3 });
  assert.deepEqual(requests.slice(1).map(({ url, body }) => [url.split('/').at(-1), JSON.parse(body!).prefixes]), [
    ['submission-photos', ['a.jpg']],
    ['story-photos', ['b.jpg', 'c.jpg']],
  ]);
  const down = project({ refuse: { due_photo_files: { code: '42501', message: 'x' } } });
  assert.equal((await down.ask({ action: 'sweep' }, {})).status, 502, 'whoever runs it has to see that it fails');
  assert.equal((await down.ask(CONFIRM)).status, 200, 'a confirmed photo does not depend on it');
});
