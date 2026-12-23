/**
 * The walk from one point to another.
 *
 * Question: `{ "from": {"lat", "lng"}, "to": {"lat", "lng"} }`
 * Answer:   `{ "path": [[lat, lng], …] }`, or `{ "error": code }`.
 *
 * No answer is kept: the start is where somebody stands right now.
 */

import { distanceInMetres, isPoint, pointOf, rounded } from '../_shared/geo.ts';
import { type FunctionSetup, handlerFor, onlyFields, Refusal } from '../_shared/http.ts';
import { Provider } from '../_shared/provider.ts';

/** Beeline. Beyond that nobody walks. The app does not even ask. */
const MAX_METRES = 10_000;

const MAX_POINTS = 5000;

/** "No route", "no road near the point", "no route between entry and exit". */
const NO_ROUTE = [2009, 2010, 2016];

export function walkingRouteHandler(
  setup: FunctionSetup,
): (request: Request) => Promise<Response> {
  // The free plan allows 40 a minute.
  const provider = new Provider(setup, { perMinute: 30, timeout: 8000 });

  return handlerFor(setup, async (question) => {
    onlyFields(question, ['from', 'to']);
    const from = pointOf(question.from);
    const to = pointOf(question.to);
    if (distanceInMetres(from, to) > MAX_METRES) {
      throw new Refusal('too_far');
    }
    const { status, body } = await provider.ask(
      '/openrouteservice/v2/directions/foot-walking/geojson',
      {
        method: 'POST',
        headers: { accept: 'application/geo+json', 'content-type': 'application/json' },
        body: JSON.stringify({
          coordinates: [
            // About ten metres: enough for the right street.
            [rounded(from.lng, 4), rounded(from.lat, 4)],
            [rounded(to.lng, 5), rounded(to.lat, 5)],
          ],
          instructions: false,
        }),
      },
    );
    const answer = body as {
      error?: { code?: unknown };
      features?: { geometry?: { coordinates?: unknown } }[];
    } | null;
    if (status !== 200) {
      const known = NO_ROUTE.includes(answer?.error?.code as number);
      throw new Refusal(known ? 'no_route' : 'upstream_down');
    }
    return { path: pathOf(answer?.features?.[0]?.geometry?.coordinates) };
  });
}

/** GeoJSON says longitude first and may add the height. */
function pathOf(coordinates: unknown): [number, number][] {
  if (
    !Array.isArray(coordinates) ||
    coordinates.length < 2 ||
    coordinates.length > MAX_POINTS ||
    !coordinates.every((point) => Array.isArray(point) && isPoint(point[1], point[0]))
  ) {
    throw new Refusal('upstream_down');
  }
  return coordinates.map(([lng, lat]) => [rounded(lat, 5), rounded(lng, 5)]);
}
