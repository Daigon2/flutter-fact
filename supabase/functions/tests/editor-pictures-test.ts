import assert from 'node:assert/strict';
import { test } from 'node:test';

import { editorPicturesHandler } from '../editor-pictures/editor_pictures.ts';
import { exif, jpeg } from './jpeg_files.ts';
import { APP_KEY, FakeProvider, setup } from './support.ts';

const ID = '7d0f0a52-0000-4000-8000-000000000001';
const TOKEN = 'token-of-the-editor';
const SECRET = 'sb_secret_test';
const LARGE = jpeg({ width: 1600, height: 1200 });
const SMALL = jpeg({ width: 800, height: 600 });
const PICTURE = { license: 'CC0', texts: [] };

/** The same picture with more picture data, `size` bytes in all. */
const heavy = (bytes: Uint8Array, size: number) => Buffer.concat([bytes.subarray(0, -2), Buffer.alloc(size - bytes.length, 0x42), bytes.subarray(-2)]);

const base64 = (bytes: Uint8Array) => Buffer.from(bytes).toString('base64');

const question = (more: Record<string, unknown> = {}) => ({
  action: 'publish',
  operation: 'op-1',
  picture: PICTURE,
  large: base64(LARGE),
  small: base64(SMALL),
  ...more,
});

/** Database and storage of the project. `refuse` lets one of its functions say no. */
function project({ refuse, unused = [], state = 'ready' }: {
  refuse?: Record<string, { code: string; message: string }>;
  unused?: string[];
  state?: string;
} = {}) {
  const provider: FakeProvider = new FakeProvider(() => {
    const { url } = provider.requests.at(-1)!;
    const name = url.split('/').at(-1)!;
    if (refuse?.[name]) {
      return Response.json(refuse[name], { status: 400 });
    }
    return Response.json({ register_picture: { data: { media_id: ID } }, finish_picture: state, unused_picture_files: unused }[name] ?? {});
  });
  const { ask } = setup(editorPicturesHandler, provider, {
    SUPABASE_URL: 'http://project.test',
    SUPABASE_SECRET_KEYS: JSON.stringify({ default: SECRET }),
  });
  return {
    ask: (body: unknown, headers: Record<string, string> = { authorization: `Bearer ${TOKEN}` }) => ask(body, headers),
    requests: provider.requests,
    paths: () => provider.requests.map(({ method, url }) => `${method} ${new URL(url).pathname}`),
  };
}

test('registers as the editor, stores as the server, then finishes', async () => {
  const { ask, requests, paths } = project();
  const answer = await ask(question());
  assert.equal(answer.status, 200);
  assert.deepEqual(await answer.json(), { media_id: ID, state: 'ready', width: 1600, height: 1200 });
  assert.deepEqual(paths(), [
    'POST /rest/v1/rpc/register_picture',
    `POST /storage/v1/object/published-media/${ID}_1600.jpg`,
    `POST /storage/v1/object/published-media/${ID}_800.jpg`,
    'POST /rest/v1/rpc/finish_picture',
    'POST /rest/v1/rpc/unused_picture_files',
  ]);
  assert.equal(requests[0].headers.authorization, `Bearer ${TOKEN}`);
  assert.equal(requests[0].headers.apikey, APP_KEY);
  for (const request of requests.slice(1)) {
    assert.equal(request.headers.apikey, SECRET);
    assert.equal(request.headers.authorization, undefined);
  }
  assert.equal(requests[1].headers['content-type'], 'image/jpeg');
  assert.equal(requests[1].headers['cache-control'], 'max-age=3600');
  const finished = JSON.parse(requests[3].body!);
  assert.deepEqual([finished.p_large.byte_size, finished.p_large.width, finished.p_small.height], [LARGE.length, 1600, 600]);
});

test('takes files of exactly the size allowed', async () => {
  const { ask } = project();
  const answer = await ask(question({ large: base64(heavy(LARGE, 1024 * 1024)), small: base64(heavy(SMALL, 300 * 1024)) }));
  assert.equal(answer.status, 200);
});

test('the fingerprint in the receipt covers both files', async () => {
  const fingerprints = new Set<string>();
  for (const more of [{}, { small: base64(jpeg({ width: 800, height: 600, noise: 0x43 })) }, { large: base64(jpeg({ width: 1600, height: 1200, noise: 0x43 })) }]) {
    const { ask, requests } = project();
    await ask(question(more));
    fingerprints.add(JSON.parse(requests[0].body!).p_payload.file_sha256);
  }
  assert.equal(fingerprints.size, 3);
});

test('what is stored carries no position', async () => {
  const { ask, requests } = project();
  await ask(question({ large: base64(jpeg({ width: 1600, height: 1200, extras: [exif({ orientation: 1, more: 'GPS' })] })) }));
  assert.deepEqual(Buffer.from(requests[1].body as unknown as Uint8Array), Buffer.from(LARGE));
});

test('refuses bad files before anything is stored or registered', async () => {
  const cases: [string, Record<string, unknown>][] = [
    ['not_a_jpeg', { large: base64(Buffer.from('\x89PNG\r\n\x1a\n', 'latin1')) }],
    ['not_a_jpeg', { small: base64(Buffer.from('<svg/>')) }],
    ['rotated_picture', { large: base64(jpeg({ width: 1600, height: 1200, extras: [exif({ orientation: 6 })] })) }],
    ['wrong_dimensions', { large: base64(jpeg({ width: 1601, height: 1200 })) }],
    ['wrong_dimensions', { large: base64(jpeg({ width: 65535, height: 65535 })) }],
    ['wrong_dimensions', { small: base64(jpeg({ width: 801, height: 601 })) }],
    ['wrong_dimensions', { small: base64(jpeg({ width: 600, height: 800 })) }],
    ['wrong_dimensions', { large: base64(jpeg({ width: 100, height: 75 })) }],
    ['invalid_request', { large: '§§§' }],
    ['invalid_request', { large: 5 }],
    ['file_too_large', { large: base64(heavy(jpeg({ width: 1600, height: 1200 }), 1024 * 1024 + 1)) }],
    ['file_too_large', { small: base64(heavy(jpeg({ width: 800, height: 600 }), 300 * 1024 + 1)) }],
    ['invalid_request', { path: 'somewhere/else.jpg' }],
    ['invalid_request', { action: 'delete' }],
    ['invalid_request', { operation: undefined }],
  ];
  for (const [code, more] of cases) {
    const { ask, requests } = project();
    const answer = await ask(question(more));
    assert.equal((await answer.json()).error, code, JSON.stringify(more).slice(0, 60));
    assert.equal(requests.length, 0);
  }
});

test('who may is decided by the database, and nothing is stored without it', async () => {
  for (const [code, message, status] of [
    ['42501', 'editor role required', 403],
    ['42501', 'permission denied for function register_picture', 401],
    ['22023', 'operation_id payload conflict', 400],
  ] as const) {
    const { ask, paths } = project({ refuse: { register_picture: { code, message } } });
    assert.equal((await ask(question())).status, status);
    assert.deepEqual(paths(), ['POST /rest/v1/rpc/register_picture']);
  }
  const { ask, requests } = project();
  assert.equal((await ask(question(), {})).status, 401);
  assert.equal((await ask(question(), { authorization: `Bearer ${APP_KEY}` })).status, 401);
  assert.equal(requests.length, 0);
});

test('withdraws, then deletes the files nobody points to', async () => {
  const { ask, requests } = project({ unused: [`${ID}_1600.jpg`, `${ID}_800.jpg`] });
  const answer = await ask({ action: 'withdraw', operation: 'op-2', media_id: ID, reason: 'Rechte' });
  assert.deepEqual(await answer.json(), { media_id: ID, state: 'blocked' });
  assert.equal(requests.at(-1)!.method, 'DELETE');
  assert.deepEqual(JSON.parse(requests.at(-1)!.body!), { prefixes: [`${ID}_1600.jpg`, `${ID}_800.jpg`] });
});

test('a picture that cannot be withdrawn is a conflict, and a failed clean-up is not', async () => {
  const taken = project({ refuse: { withdraw_picture: { code: '40001', message: 'ready picture required' } } });
  assert.equal((await taken.ask({ action: 'withdraw', operation: 'op', media_id: ID, reason: 'x' })).status, 409);
  const untidy = project({ refuse: { unused_picture_files: { code: '42501', message: 'x' } } });
  assert.equal((await untidy.ask(question())).status, 200);
});
