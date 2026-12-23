import assert from 'node:assert/strict';
import { test } from 'node:test';

import { Memory } from '../place-search/memory.ts';
import { placeSearchHandler } from '../place-search/place_search.ts';
import { FakeProvider, PROVIDER_KEY, setup } from './support.ts';

/** Hand-written after the Pelias documentation, not a recorded answer. */
const feature = (
  properties: Record<string, unknown>,
  coordinates: unknown = [11.5755, 48.1373],
): unknown => ({
  type: 'Feature',
  geometry: { type: 'Point', coordinates },
  properties: { gid: 'x', confidence: 1, country_a: 'DEU', country: 'Deutschland', ...properties },
});
const answerWith = (...features: unknown[]): FakeProvider =>
  FakeProvider.json({ type: 'FeatureCollection', geocoding: { query: {} }, features });

const HOUSE = feature({
  layer: 'address',
  name: 'Marienplatz 1',
  street: 'Marienplatz',
  housenumber: '1',
  postalcode: '80331',
  locality: 'München',
  county: 'München',
  region: 'Bayern',
});

test('answers with name, detail, kind and point only', async () => {
  const { ask } = setup(
    placeSearchHandler,
    answerWith(
      HOUSE,
      feature({
        layer: 'venue',
        name: 'Kloster Andechs',
        street: 'Bergstraße',
        housenumber: '2',
        postalcode: '82346',
        locality: 'Andechs',
      }),
      feature({ layer: 'street', name: 'Sendlinger Straße', locality: 'München' }),
      feature({ layer: 'neighbourhood', name: 'Haidhausen', locality: 'München', region: 'Bayern' }),
      feature({ layer: 'locality', name: 'Andechs', county: 'Starnberg', region: 'Bayern' }),
      feature({ layer: 'region', name: 'Bayern' }),
    ),
  );
  const answer = await ask({ text: 'Marienplatz 1', lang: 'de' });
  assert.equal(answer.status, 200);
  const { places } = await answer.json();
  assert.deepEqual(places[0], {
    name: 'Marienplatz 1',
    detail: '80331 München',
    kind: 'spot',
    lat: 48.1373,
    lng: 11.5755,
  });
  assert.deepEqual(
    places.slice(1).map((p: Record<string, unknown>) => [p.name, p.detail, p.kind]),
    [
      ['Kloster Andechs', 'Bergstraße 2, 82346 Andechs', 'spot'],
      ['Sendlinger Straße', 'München', 'street'],
      ['Haidhausen', 'München, Bayern, Deutschland', 'district'],
      ['Andechs', 'Starnberg, Deutschland', 'city'],
      ['Bayern', 'Deutschland', 'region'],
    ],
  );
});

test('names the country only when the hits lie in different ones', async () => {
  const { ask } = setup(
    placeSearchHandler,
    answerWith(HOUSE, feature({
      layer: 'address',
      name: 'Marienplatz 1',
      locality: 'Graz',
      postalcode: '8020',
      country_a: 'AUT',
      country: 'Österreich',
    })),
  );
  const { places } = await (await ask({ text: 'Marienplatz 1', lang: 'de' })).json();
  assert.deepEqual(places.map((p: { detail: string }) => p.detail), [
    '80331 München, Deutschland',
    '8020 Graz, Österreich',
  ]);
});

test('drops doubles and unreadable hits and shows six at most', async () => {
  const many = Array.from({ length: 8 }, (_, i) =>
    feature({ layer: 'venue', name: `Ort ${i}`, locality: 'München' }));
  const { ask } = setup(
    placeSearchHandler,
    answerWith(
      HOUSE,
      HOUSE,
      null,
      feature({ layer: 'venue' }),
      feature({ layer: 'venue', name: 'Ohne Punkt' }, []),
      feature({ layer: 'venue', name: 'Daneben' }, [11, 95]),
      ...many,
    ),
  );
  const { places } = await (await ask({ text: 'Ort', lang: 'de' })).json();
  assert.deepEqual(places.map((p: { name: string }) => p.name), [
    'Marienplatz 1', 'Ort 0', 'Ort 1', 'Ort 2', 'Ort 3', 'Ort 4',
  ]);
});

test('nothing found is an empty list', async () => {
  const { ask } = setup(placeSearchHandler, answerWith());
  assert.deepEqual(await (await ask({ text: 'qqqq', lang: 'de' })).json(), { places: [] });
});

test('the provider learns text, language and the rough area only', async () => {
  const { ask, provider } = setup(placeSearchHandler, answerWith(HOUSE));
  await ask(
    { text: '  Marienplatz   1 ', lang: 'de', near: { lat: 48.13749, lng: 11.57549 } },
    { 'x-forwarded-for': '203.0.113.7', authorization: 'Bearer session' },
  );
  const [sent] = provider.requests;
  const url = new URL(sent.url);
  assert.equal(url.origin + url.pathname, 'https://api.heigit.org/pelias/v1/autocomplete');
  assert.deepEqual(Object.fromEntries(url.searchParams), {
    text: 'Marienplatz 1',
    lang: 'de',
    size: '10',
    'focus.point.lat': '48.1',
    'focus.point.lon': '11.6',
  });
  assert.equal(sent.method, 'GET');
  assert.deepEqual(sent.headers, { accept: 'application/json', authorization: PROVIDER_KEY });
});

test('refuses texts and fields it does not know', async () => {
  const { ask, provider } = setup(placeSearchHandler, answerWith(HOUSE));
  const bad: unknown[] = [
    {},
    { text: 'Mü', lang: 'de' },
    { text: ' Mü  ', lang: 'de' },
    { text: 'a'.repeat(121), lang: 'de' },
    { text: 'Marien\u0000platz', lang: 'de' },
    { text: 7, lang: 'de' },
    { text: 'Marienplatz' },
    { text: 'Marienplatz', lang: 'deutsch' },
    { text: 'Marienplatz', lang: 'de', near: { lat: 100, lng: 0 } },
    { text: 'Marienplatz', lang: 'de', near: null },
    { text: 'Marienplatz', lang: 'de', layers: 'venue' },
  ];
  for (const body of bad) {
    assert.equal((await ask(body)).status, 400, JSON.stringify(body));
  }
  assert.equal(provider.requests.length, 0);
  // 120 characters count as characters, not as UTF-16 units.
  assert.equal((await ask({ text: '𝔐'.repeat(120), lang: 'de' })).status, 200);
});

test('the same question within ten minutes is answered from memory', async () => {
  const { ask, provider, clock } = setup(placeSearchHandler, answerWith(HOUSE));
  const question = { text: 'Marienplatz 1', lang: 'de', near: { lat: 48.14, lng: 11.6 } };
  const first = await (await ask(question)).json();
  const again = await (await ask({ ...question, near: { lat: 48.09, lng: 11.58 } })).json();
  assert.deepEqual(again, first);
  assert.equal(provider.requests.length, 1);

  await ask({ ...question, lang: 'en' });
  assert.equal(provider.requests.length, 2);
  clock.now += 10 * 60_000;
  await ask(question);
  assert.equal(provider.requests.length, 3);
});

test('what has expired is gone with the next request, whatever that asks for', () => {
  let now = 0;
  const memory = new Memory<string>(() => now, { lifetime: 100, size: 3 });
  memory.set('a', 'A');
  now = 50;
  memory.set('b', 'B');
  assert.equal(memory.get('a'), 'A');
  now = 100;
  memory.sweep();
  assert.equal(memory.size, 1);
  assert.equal(memory.get('a'), undefined);
  assert.equal(memory.get('b'), 'B');

  // Written again counts as new, and the oldest leaves first.
  memory.set('c', 'C');
  now = 140;
  memory.set('b', 'B2');
  memory.set('d', 'D');
  memory.set('e', 'E');
  assert.equal(memory.size, 3);
  assert.equal(memory.get('c'), undefined);
  now = 200;
  memory.sweep();
  assert.equal(memory.get('b'), 'B2');
});

test('a failure is not remembered', async () => {
  const { ask, provider } = setup(placeSearchHandler, FakeProvider.json({}, 500));
  assert.equal((await ask({ text: 'Marienplatz', lang: 'de' })).status, 502);
  provider.answer = () => Response.json({ features: [HOUSE] });
  assert.equal((await ask({ text: 'Marienplatz', lang: 'de' })).status, 200);
});

test('an answer that is no list counts as provider trouble', async () => {
  for (const [body, status] of [[{}, 200], [[], 200], [{ features: {} }, 200], [{}, 400]] as const) {
    const { ask } = setup(placeSearchHandler, FakeProvider.json(body, status));
    assert.equal((await ask({ text: 'Marienplatz', lang: 'de' })).status, 502);
  }
});

test('stays below the hundred per minute of the free plan', async () => {
  const { ask, provider } = setup(placeSearchHandler, answerWith(HOUSE));
  for (let i = 0; i < 80; i++) {
    assert.equal((await ask({ text: `Straße ${i}`, lang: 'de' })).status, 200);
  }
  assert.equal((await ask({ text: 'Straße 80', lang: 'de' })).status, 429);
  // What is in memory still works.
  assert.equal((await ask({ text: 'Straße 79', lang: 'de' })).status, 200);
  assert.equal(provider.requests.length, 80);
});
