/**
 * Addresses and places while somebody types.
 *
 * Question: `{ "text", "lang", "near"?: {"lat", "lng"} }`
 * Answer:   `{ "places": [{ "name", "detail", "kind", "lat", "lng" }] }`, best
 * first, or `{ "error": code }`.
 *
 * The provider runs Pelias:
 * https://github.com/pelias/documentation/blob/master/autocomplete.md
 */

import { isPoint, pointOf, rounded } from '../_shared/geo.ts';
import { type FunctionSetup, handlerFor, onlyFields, Refusal } from '../_shared/http.ts';
import { Provider } from '../_shared/provider.ts';

type Kind = 'spot' | 'street' | 'district' | 'city' | 'region';

interface Place {
  name: string;
  detail: string;
  kind: Kind;
  lat: number;
  lng: number;
}

/** The same bounds as `PlaceQuery` in the app. */
const MIN_LENGTH = 3;
const MAX_LENGTH = 120;

/** More than are shown, because doubles drop out. */
const ASKED = 10;
const SHOWN = 6;

const REMEMBER = 10 * 60_000;
const REMEMBERED = 200;

const KINDS: Record<string, Kind> = {
  venue: 'spot',
  address: 'spot',
  street: 'street',
  neighbourhood: 'district',
  macrohood: 'district',
  borough: 'district',
  postalcode: 'district',
  locality: 'city',
  localadmin: 'city',
};

export function placeSearchHandler(
  setup: FunctionSetup,
): (request: Request) => Promise<Response> {
  // The free plan allows 100 a minute.
  const provider = new Provider(setup, { perMinute: 80, timeout: 5000 });

  // In memory only, and without a trace of who asked. „Marienplatz“ is typed by
  // many, and every letter less at the provider counts.
  const memory = new Map<string, { places: Place[]; until: number }>();

  return handlerFor(setup, async (question) => {
    const query = queryOf(question);
    const known = memory.get(query);
    if (known !== undefined && setup.now() < known.until) {
      return { places: known.places };
    }
    const { status, body } = await provider.ask(`/pelias/v1/autocomplete?${query}`, {
      method: 'GET',
      headers: { accept: 'application/json' },
    });
    const features = (body as { features?: unknown } | null)?.features;
    if (status !== 200 || !Array.isArray(features)) {
      throw new Refusal('upstream_down');
    }
    const places = placesOf(features);
    memory.delete(query);
    memory.set(query, { places, until: setup.now() + REMEMBER });
    if (memory.size > REMEMBERED) {
      memory.delete(memory.keys().next().value as string);
    }
    return { places };
  });
}

function queryOf(question: Record<string, unknown>): string {
  onlyFields(question, ['text', 'lang', 'near']);
  const { lang } = question;
  if (typeof question.text !== 'string' || typeof lang !== 'string' || !/^[a-z]{2}$/.test(lang)) {
    throw new Refusal('invalid_request');
  }
  const text = question.text.trim().replaceAll(/\s+/g, ' ');
  const length = [...text].length;
  if (length < MIN_LENGTH || length > MAX_LENGTH || /\p{Cc}/u.test(text)) {
    throw new Refusal('invalid_request');
  }
  const query = new URLSearchParams({ text, lang, size: `${ASKED}` });
  if ('near' in question) {
    // Some ten kilometres, whatever the app sends.
    const near = pointOf(question.near);
    query.set('focus.point.lat', near.lat.toFixed(1));
    query.set('focus.point.lon', near.lng.toFixed(1));
  }
  return query.toString();
}

function placesOf(features: unknown[]): Place[] {
  const hits = features.map(hitOf).filter((hit) => hit !== null);
  const sameCountry = new Set(hits.map((hit) => hit.text('country_a'))).size < 2;
  const places = new Map<string, Place>();
  for (const { text, lat, lng } of hits) {
    const name = text('name');
    if (name === null) {
      continue;
    }
    const kind = KINDS[text('layer') ?? ''] ?? 'region';
    const town = text('locality') ?? text('localadmin');
    const area = text('county') ?? text('region');
    const street = [text('street'), text('housenumber')].filter(Boolean).join(' ');
    const postcode = text('postalcode');
    const parts = kind === 'spot' || kind === 'street'
      ? [
        kind === 'spot' ? street : null,
        town === null ? area : [postcode, town].filter(Boolean).join(' '),
        sameCountry ? null : text('country'),
      ]
      // Villages of the same name differ by their district.
      : [town, area, text('country')];
    // „München, München“ says nothing.
    const detail = [...new Set(parts)].filter((part) => part && part !== name).join(', ');
    const id = `${name}\n${detail}`;
    if (!places.has(id)) {
      places.set(id, { name, detail, kind, lat, lng });
    }
  }
  return [...places.values()].slice(0, SHOWN);
}

function hitOf(feature: unknown): {
  text: (key: string) => string | null;
  lat: number;
  lng: number;
} | null {
  const { geometry, properties } = (feature ?? {}) as {
    geometry?: { coordinates?: unknown };
    properties?: Record<string, unknown>;
  };
  const point = geometry?.coordinates;
  if (!properties || !Array.isArray(point) || !isPoint(point[1], point[0])) {
    return null;
  }
  return {
    text: (key) => {
      const value = properties[key];
      return typeof value === 'string' && value.trim() !== '' ? value.trim() : null;
    },
    lat: rounded(point[1], 5),
    lng: rounded(point[0], 5),
  };
}
