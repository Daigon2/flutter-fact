import { walkingRouteHandler } from './walking_route.ts';

Deno.serve(walkingRouteHandler({
  env: (name) => Deno.env.get(name),
  fetch: (url, init) => fetch(url, init),
  now: () => Date.now(),
}));
