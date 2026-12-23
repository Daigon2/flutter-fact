import { placeSearchHandler } from './place_search.ts';

Deno.serve(placeSearchHandler({
  env: (name) => Deno.env.get(name),
  fetch: (url, init) => fetch(url, init),
  now: () => Date.now(),
}));
