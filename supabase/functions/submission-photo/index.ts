import { submissionPhotoHandler } from './submission_photo.ts';

Deno.serve(submissionPhotoHandler({
  env: (name) => Deno.env.get(name),
  fetch: (url, init) => fetch(url, init),
  now: () => Date.now(),
}));
