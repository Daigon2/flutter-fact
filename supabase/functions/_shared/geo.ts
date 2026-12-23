/** Points on the map, checked and rounded. */

import { onlyFields, record, Refusal } from './http.ts';

export interface Point {
  lat: number;
  lng: number;
}

/** Whether both numbers are a place on earth. */
export function isPoint(lat: unknown, lng: unknown): boolean {
  return (
    typeof lat === 'number' &&
    typeof lng === 'number' &&
    Math.abs(lat) <= 90 &&
    Math.abs(lng) <= 180
  );
}

/** The point in a question, refused if it is none. */
export function pointOf(value: unknown): Point {
  const point = record(value);
  onlyFields(point, ['lat', 'lng']);
  if (!isPoint(point.lat, point.lng)) {
    throw new Refusal('invalid_request');
  }
  return { lat: point.lat as number, lng: point.lng as number };
}

export function rounded(value: number, digits: number): number {
  return Number(value.toFixed(digits));
}

/** Great circle in metres. */
export function distanceInMetres(a: Point, b: Point): number {
  const radians = (degrees: number): number => (degrees * Math.PI) / 180;
  const h =
    Math.sin(radians(b.lat - a.lat) / 2) ** 2 +
    Math.cos(radians(a.lat)) *
      Math.cos(radians(b.lat)) *
      Math.sin(radians(b.lng - a.lng) / 2) ** 2;
  return 2 * 6371000 * Math.asin(Math.sqrt(h));
}
