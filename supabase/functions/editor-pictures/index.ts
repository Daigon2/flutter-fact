import { editorPicturesHandler } from './editor_pictures.ts';

Deno.serve(editorPicturesHandler({
  env: (name) => Deno.env.get(name),
  fetch: (url, init) => fetch(url, init),
  now: () => Date.now(),
}));
