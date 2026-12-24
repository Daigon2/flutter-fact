import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { walkingRouteHandler } from '../walking-route/walking_route.ts';
import { APP_KEY, FakeProvider, PROVIDER_KEY, post, setup } from './support.ts';

const QUESTION = { from: { lat: 48.1375, lng: 11.5755 }, to: { lat: 48.142, lng: 11.58 } };

async function codeOf(answer: Response): Promise<[number, string]> {
  return [answer.status, (await answer.json()).error];
}

test('without the secret it says so and asks nobody', async () => {
  for (const key of [undefined, '', '  ']) {
    const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json({}), {
      ORS_API_KEY: key,
    });
    assert.deepEqual(await codeOf(await ask(QUESTION)), [503, 'not_configured']);
    assert.equal(provider.requests.length, 0);
  }
});

test('a secret set later works without a new deployment', async () => {
  const { ask, variables, provider } = setup(walkingRouteHandler, FakeProvider.json({}), {
    ORS_API_KEY: undefined,
  });
  await ask(QUESTION);
  variables.ORS_API_KEY = ` ${PROVIDER_KEY}\n`;
  await ask(QUESTION);
  assert.equal(provider.requests[0].headers.authorization, PROVIDER_KEY);
});

test('a refused key is a setup problem, not a limit', async () => {
  for (const status of [401, 403]) {
    const { ask } = setup(
      walkingRouteHandler,
      FakeProvider.json({ error: 'Access to this API has been disallowed' }, status),
    );
    assert.deepEqual(await codeOf(await ask(QUESTION)), [503, 'not_configured']);
  }
});

test('used up for today: quarter of an hour without asking', async () => {
  const { ask, provider, clock } = setup(
    walkingRouteHandler,
    FakeProvider.json({ error: 'Quota exceeded' }, 403),
  );
  assert.deepEqual(await codeOf(await ask(QUESTION)), [429, 'limit_reached']);
  clock.now += 15 * 60_000 - 1;
  assert.deepEqual(await codeOf(await ask(QUESTION)), [429, 'limit_reached']);
  assert.equal(provider.requests.length, 1);
  clock.now += 1;
  await ask(QUESTION);
  assert.equal(provider.requests.length, 2);
});

test('too fast: one minute without asking', async () => {
  const { ask, provider, clock } = setup(walkingRouteHandler, FakeProvider.json({}, 429));
  assert.deepEqual(await codeOf(await ask(QUESTION)), [429, 'limit_reached']);
  clock.now += 59_999;
  await ask(QUESTION);
  assert.equal(provider.requests.length, 1);
  clock.now += 1;
  await ask(QUESTION);
  assert.equal(provider.requests.length, 2);
});

test('says how long the pause lasts, so the app waits no longer than that', async () => {
  for (const [body, status, seconds] of [
    [{}, 429, 60],
    [{ error: 'Quota exceeded' }, 403, 900],
  ] as const) {
    const { ask, clock } = setup(walkingRouteHandler, FakeProvider.json(body, status));
    assert.equal((await (await ask(QUESTION)).json()).retryAfter, seconds);
    clock.now += 20_500;
    assert.equal((await (await ask(QUESTION)).json()).retryAfter, seconds - 20);
  }
});

test('every other trouble is one code, without the cause', async () => {
  const troubles: FakeProvider['answer'][] = [
    () => new Response('down', { status: 500 }),
    () => new Response('gone', { status: 410 }),
    () => new Response(null, { status: 302, headers: { location: 'https://example.org/' } }),
    () => new Response('<html>', { status: 200 }),
    () => new Response('x'.repeat(2 * 1024 * 1024 + 1), { status: 200 }),
    () => Promise.reject(new TypeError('connect api.heigit.org 48.1375')),
  ];
  for (const trouble of troubles) {
    const { ask, provider } = setup(walkingRouteHandler, new FakeProvider(trouble));
    assert.deepEqual(await codeOf(await ask(QUESTION)), [502, 'upstream_down']);
    assert.equal(provider.requests.length, 1);
  }
});

test('the request carries a time limit', async () => {
  let signal: AbortSignal | null | undefined;
  const { ask } = setup(
    walkingRouteHandler,
    new FakeProvider((given) => {
      signal = given;
      throw new DOMException('', 'TimeoutError');
    }),
  );
  assert.deepEqual(await codeOf(await ask(QUESTION)), [502, 'upstream_down']);
  assert.ok(signal instanceof AbortSignal);
});

test('accepts every publishable key of the project and the old anon key', async () => {
  const env = {
    SUPABASE_PUBLISHABLE_KEYS: JSON.stringify({ default: APP_KEY, web: 'sb_publishable_web' }),
    SUPABASE_ANON_KEY: 'old-anon',
  };
  const { handler } = setup(walkingRouteHandler, FakeProvider.json({}, 500), env);
  const status = async (apikey: string): Promise<number> =>
    (await handler(post(JSON.stringify(QUESTION), { apikey }, false))).status;
  assert.equal(await status(APP_KEY), 502);
  assert.equal(await status('sb_publishable_web'), 502);
  assert.equal(await status('old-anon'), 502);
  assert.equal(await status('default'), 401);
});

test('without any known key nobody gets in', async () => {
  for (const keys of [undefined, '', 'no json', '[]', '{"default":""}']) {
    const { handler } = setup(walkingRouteHandler, FakeProvider.json({}), {
      SUPABASE_PUBLISHABLE_KEYS: keys,
    });
    const answer = await handler(post(JSON.stringify(QUESTION), { apikey: '' }, false));
    assert.equal(answer.status, 401);
  }
});

// What cannot be seen from outside, read from the sources.
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const sources = readdirSync(root, { recursive: true, encoding: 'utf8' })
  .map((path) => path.replaceAll('\\', '/'))
  .filter((path) => path.endsWith('.ts') && !path.startsWith('tests/'));

// Node reads `value as number <= 0` as a comparison, the edge runtime as the start of
// type arguments. There the function did not even start, and no test here saw it.
test('no comparison right behind a type, the edge runtime cannot read it', () => {
  for (const path of sources) {
    const text = readFileSync(join(root, path), 'utf8');
    assert.doesNotMatch(text, /\bas (?:number|string|boolean|unknown|bigint)\s*</, path);
  }
});

test('no function writes to the log', () => {
  assert.ok(sources.length >= 6);
  for (const path of sources) {
    const text = readFileSync(join(root, path), 'utf8');
    assert.doesNotMatch(text, /console\.|x-forwarded-for|x-real-ip/i, path);
  }
});

test('only the entry points know Deno', () => {
  for (const path of sources.filter((path) => !path.endsWith('/index.ts'))) {
    assert.doesNotMatch(readFileSync(join(root, path), 'utf8'), /\bDeno\b/, path);
  }
});

test('only the entry points use a package', () => {
  for (const path of sources) {
    const packages = [...readFileSync(join(root, path), 'utf8').matchAll(/from '((?!\.{1,2}\/)[^']+)'/g)].map((match) => match[1]);
    assert.deepEqual(packages, path === 'ask-place/index.ts' ? ['npm:@anthropic-ai/sdk@1.25.0'] : [], path);
  }
});

test('config.toml lets every function check its callers itself', () => {
  const config = readFileSync(join(root, '..', 'config.toml'), 'utf8').replaceAll('\r', '');
  for (const name of ['walking-route', 'place-search', 'ask-place']) {
    assert.match(config, new RegExp(`\\[functions\\.${name}\\]\\n(#.*\\n)*verify_jwt = false\\n`));
    assert.ok(sources.includes(`${name}/index.ts`));
  }
});
