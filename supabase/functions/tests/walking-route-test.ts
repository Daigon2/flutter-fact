import assert from 'node:assert/strict';
import { test } from 'node:test';

import { walkingRouteHandler } from '../walking-route/walking_route.ts';
import { APP_KEY, FakeProvider, PROVIDER_KEY, post, setup } from './support.ts';

const FROM = { lat: 48.137512, lng: 11.575549 };
const TO = { lat: 48.142, lng: 11.58 };

const line = (coordinates: unknown): unknown => ({
  type: 'FeatureCollection',
  features: [
    {
      type: 'Feature',
      properties: { summary: { distance: 900, duration: 640 }, way_points: [0, 2] },
      geometry: { type: 'LineString', coordinates },
    },
  ],
});

const GOOD = line([
  [11.5755001, 48.1375009],
  [11.578, 48.14, 519.3],
  [11.58, 48.142],
]);

test('answers with nothing but the path, latitude first', async () => {
  const { ask } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const answer = await ask({ from: FROM, to: TO });
  assert.equal(answer.status, 200);
  assert.equal(answer.headers.get('cache-control'), 'no-store');
  assert.deepEqual(await answer.json(), {
    path: [
      [48.1375, 11.5755],
      [48.14, 11.578],
      [48.142, 11.58],
    ],
  });
});

test('the provider learns two rounded points and nothing about the person', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  await ask({ from: FROM, to: TO }, {
    authorization: 'Bearer session-of-a-person',
    'x-forwarded-for': '203.0.113.7',
    'user-agent': 'FACT/1.0 (Pixel 8)',
  });
  const [sent] = provider.requests;
  assert.equal(
    sent.url,
    'https://api.heigit.org/openrouteservice/v2/directions/foot-walking/geojson',
  );
  assert.equal(sent.method, 'POST');
  assert.equal(sent.redirect, 'manual');
  assert.deepEqual(JSON.parse(sent.body ?? ''), {
    // GeoJSON order, and the start only to about ten metres.
    coordinates: [[11.5755, 48.1375], [11.58, 48.142]],
    instructions: false,
  });
  assert.deepEqual(Object.keys(sent.headers).sort(), [
    'accept',
    'authorization',
    'content-type',
  ]);
  assert.equal(sent.headers.authorization, PROVIDER_KEY);
});

test('refuses everything that is not exactly two coordinates', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const bad: unknown[] = [
    {},
    [],
    null,
    'text',
    { from: FROM },
    { from: FROM, to: TO, profile: 'driving-car' },
    { from: { ...FROM, name: 'x' }, to: TO },
    { from: { lat: '48.1', lng: 11.5 }, to: TO },
    { from: { lat: 91, lng: 11.5 }, to: TO },
    { from: { lat: 48.1, lng: -181 }, to: TO },
    { from: { lat: null, lng: 11.5 }, to: TO },
    { from: [48.1, 11.5], to: TO },
  ];
  for (const body of bad) {
    const answer = await ask(body);
    assert.equal(answer.status, 400, JSON.stringify(body));
    assert.deepEqual(await answer.json(), { error: 'invalid_request' });
  }
  assert.equal(provider.requests.length, 0);
});

test('refuses broken and oversized bodies', async () => {
  const { handler, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  assert.equal((await handler(post('{"from":'))).status, 400);
  const huge = JSON.stringify({ from: FROM, to: TO, x: 'a'.repeat(5000) });
  assert.equal((await handler(post(huge))).status, 400);
  assert.equal(provider.requests.length, 0);
});

test('more than ten kilometres is no walk', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const answer = await ask({ from: FROM, to: { lat: 48.24, lng: 11.575549 } });
  assert.equal(answer.status, 422);
  assert.deepEqual(await answer.json(), { error: 'too_far' });
  assert.equal(provider.requests.length, 0);

  assert.equal(
    (await ask({ from: FROM, to: { lat: 48.2265, lng: 11.575549 } })).status,
    200,
  );
});

/** `count` points, each `metres` north of the one before, the first that far from FROM. */
const north = (count: number, metres = 100): { lat: number; lng: number }[] =>
  Array.from({ length: count }, (_, i) => ({
    lat: FROM.lat + ((i + 1) * metres * 180) / (Math.PI * 6371000),
    lng: FROM.lng,
  }));

test('a whole tour is one question to the provider', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const answer = await ask({ from: FROM, stops: [TO, { lat: 48.14, lng: 11.57 }, FROM] });
  assert.equal(answer.status, 200);
  assert.equal(((await answer.json()) as { path: unknown[] }).path.length, 3);
  assert.equal(provider.requests.length, 1);
  assert.deepEqual(JSON.parse(provider.requests[0].body ?? ''), {
    // Home again is as coarse as setting off: it is the same front door.
    coordinates: [[11.5755, 48.1375], [11.58, 48.142], [11.57, 48.14], [11.5755, 48.1375]],
    instructions: false,
  });
});

test('a question with a destination goes out as before, even to where one stands', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  await ask({ from: FROM, to: FROM });
  assert.deepEqual(JSON.parse(provider.requests[0].body ?? '').coordinates, [
    [11.5755, 48.1375],
    [11.57555, 48.13751],
  ]);
});

test('one to twenty-one stops, also with every digit a phone knows', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  for (const [count, status] of [[0, 400], [1, 200], [21, 200], [22, 400]] as const) {
    assert.equal((await ask({ from: FROM, stops: north(count) })).status, status, `${count}`);
  }
  assert.equal(JSON.parse(provider.requests[1].body ?? '').coordinates.length, 22);
  const long = { lat: -48.13751234567891, lng: -111.57554912345678 };
  assert.equal((await ask({ from: long, stops: Array(21).fill(long) })).status, 200);
});

test('no leg of a tour is longer than ten kilometres', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  assert.equal((await ask({ from: FROM, stops: north(3, 9_999.9) })).status, 200);
  const [near, far] = [north(1), north(1, 10_101)];
  for (const stops of [north(1, 10_001), [...near, ...far, ...near]]) {
    const answer = await ask({ from: FROM, stops });
    assert.equal(answer.status, 422);
    assert.deepEqual(await answer.json(), { error: 'too_far' });
  }
  assert.equal(provider.requests.length, 1);
});

test('stops or a destination, never both and never something else', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const bad: unknown[] = [
    { from: FROM, to: TO, stops: [TO] },
    { from: FROM, to: TO, stops: null },
    { stops: [TO] },
    { from: FROM, stops: TO },
    { from: FROM, stops: '[]' },
    { from: FROM, stops: null },
    { from: FROM, stops: [TO, null] },
    { from: FROM, stops: [{ ...TO, name: 'home' }] },
    { from: FROM, stops: [{ lat: 91, lng: 11.5 }] },
  ];
  for (const body of bad) {
    const answer = await ask(body);
    assert.equal(answer.status, 400, JSON.stringify(body));
    assert.deepEqual(await answer.json(), { error: 'invalid_request' });
  }
  assert.equal(provider.requests.length, 0);
});

test('no route between two points is its own answer', async () => {
  for (const code of [2009, 2010, 2016]) {
    const { ask } = setup(
      walkingRouteHandler,
      FakeProvider.json({ error: { code, message: 'near 11.5755 48.1375' } }, 404),
    );
    const answer = await ask({ from: FROM, to: TO });
    assert.equal(answer.status, 422);
    // The provider's message carries the position and stays here.
    assert.deepEqual(await answer.json(), { error: 'no_route' });
  }
});

test('an answer that is no line counts as provider trouble', async () => {
  const bad: unknown[] = [
    {},
    { features: [] },
    line([]),
    line([[11.5, 48.1]]),
    line([[11.5, 48.1], ['x', 48.1]]),
    line([[11.5, 48.1], [11.5, 200]]),
    line(Array.from({ length: 5001 }, () => [11.5, 48.1])),
    { error: { code: 2004 } },
  ];
  for (const body of bad) {
    const { ask } = setup(walkingRouteHandler, FakeProvider.json(body));
    const answer = await ask({ from: FROM, to: TO });
    assert.equal(answer.status, 502);
    assert.deepEqual(await answer.json(), { error: 'upstream_down' });
  }
});

test('a route is never kept: the same question asks again', async () => {
  const { ask, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  await ask({ from: FROM, to: TO });
  await ask({ from: FROM, to: TO });
  assert.equal(provider.requests.length, 2);
});

test('stays below the forty per minute of the free plan', async () => {
  const { ask, provider, clock } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  for (let i = 0; i < 30; i++) {
    assert.equal((await ask({ from: FROM, to: TO })).status, 200);
  }
  const answer = await ask({ from: FROM, to: TO });
  assert.equal(answer.status, 429);
  assert.deepEqual(await answer.json(), { error: 'limit_reached', retryAfter: 60 });
  assert.equal(provider.requests.length, 30);

  clock.now += 60_000;
  assert.equal((await ask({ from: FROM, to: TO })).status, 200);
});

test('no double burst across the turn of a minute', async () => {
  const { ask, clock } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const status = async (): Promise<number> => (await ask({ from: FROM, to: TO })).status;
  assert.equal(await status(), 200);
  clock.now += 50_000;
  for (let i = 0; i < 29; i++) {
    assert.equal(await status(), 200);
  }
  // Only the first question has left the last sixty seconds.
  clock.now += 10_000;
  assert.equal(await status(), 200);
  const answer = await ask({ from: FROM, to: TO });
  assert.deepEqual(await answer.json(), { error: 'limit_reached', retryAfter: 50 });
});

test('only the app may ask, and only with POST', async () => {
  const { handler, provider } = setup(walkingRouteHandler, FakeProvider.json(GOOD));
  const body = JSON.stringify({ from: FROM, to: TO });
  for (const key of [undefined, '', 'sb_publishable_other']) {
    const answer = await handler(post(body, key === undefined ? {} : { apikey: key }, false));
    assert.equal(answer.status, 401);
    assert.deepEqual(await answer.json(), { error: 'not_allowed' });
  }
  for (const method of ['GET', 'OPTIONS', 'DELETE']) {
    const answer = await handler(
      new Request('http://localhost/walking-route', { method, headers: { apikey: APP_KEY } }),
    );
    assert.equal(answer.status, 405);
    // No browser is meant to call this, so no CORS permission either.
    assert.equal(answer.headers.get('access-control-allow-origin'), null);
  }
  assert.equal(provider.requests.length, 0);
});

test('still reads 2,048 bytes and not one more', async () => {
  const body = JSON.stringify({ from: FROM, to: TO });
  for (const [bytes, status] of [[2048, 502], [2049, 400]] as const) {
    const { handler, provider } = setup(walkingRouteHandler, FakeProvider.json({}, 500));
    const padded = body.replace('{', `{${' '.repeat(bytes - Buffer.byteLength(body))}`);
    assert.equal((await handler(post(padded))).status, status);
    assert.equal(provider.requests.length, status === 502 ? 1 : 0);
  }
});
