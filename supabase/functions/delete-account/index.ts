import { deleteAccountHandler } from './delete_account.ts';

Deno.serve(deleteAccountHandler({
  env: (name) => Deno.env.get(name),
  fetch: (url, init) => fetch(url, init),
  now: () => Date.now(),
}));
