/**
 * The walk from one point to another, or past all stops of a tour.
 *
 * Question: `{ "from": {"lat", "lng"}, "to": {"lat", "lng"} }`
 *       or: `{ "from": {"lat", "lng"}, "stops": [{"lat", "lng"}, …] }`
 * Answer:   `{ "path": [[lat, lng], …] }`, or `{ "error": code }`.
 *
 * No answer is kept: the start is where somebody stands right now.
 */

import { distanceInMetres, isPoint, type Point, pointOf, rounded } from '../_shared/geo.ts';
import { type FunctionSetup, handlerFor, onlyFields, Refusal } from '../_shared/http.ts';
import { Provider } from '../_shared/provider.ts';

/** Beeline of one leg. Beyond that nobody walks. The app does not even ask. */
const MAX_METRES = 10_000;

/** Twenty stops and the way back to the start. */
const MAX_STOPS = 21;

const MAX_POINTS = 5000;

/** "No route", "no road near the point", "no route between entry and exit". */
const NO_ROUTE = [2009, 2010, 2016];

export function walkingRouteHandler(
  setup: FunctionSetup,
): (request: Request) => Promise<Response> {
  // The free plan allows 40 a minute.
  const provider = new Provider(setup, { perMinute: 30, timeout: 8000 });

  return handlerFor(setup, async (question) => {
    onlyFields(question, ['from', 'stops' in question ? 'stops' : 'to']);
    const from = pointOf(question.from);
    const stops = 'stops' in question ? stopsOf(question.stops) : [pointOf(question.to)];
    if (stops.some((stop, i) => distanceInMetres(stops[i - 1] ?? from, stop) > MAX_METRES)) {
      throw new Refusal('too_far');
    }
    // About ten metres: enough for the right street. A tour may end where it began,
    // and then the end says as much about the person as the start.
    const isStart = (stop: Point): boolean =>
      'stops' in question && stop.lat === from.lat && stop.lng === from.lng;
    const { status, body } = await provider.ask(
      '/openrouteservice/v2/directions/foot-walking/geojson',
      {
        method: 'POST',
        headers: { accept: 'application/geo+json', 'content-type': 'application/json' },
        body: JSON.stringify({
          coordinates: [
            [rounded(from.lng, 4), rounded(from.lat, 4)],
            ...stops.map((stop) => {
              const digits = isStart(stop) ? 4 : 5;
              return [rounded(stop.lng, digits), rounded(stop.lat, digits)];
            }),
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

function stopsOf(value: unknown): Point[] {
  if (!Array.isArray(value) || value.length < 1 || value.length > MAX_STOPS) {
    throw new Refusal('invalid_request');
  }
  return value.map(pointOf);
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
