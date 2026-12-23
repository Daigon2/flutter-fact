import Anthropic from 'npm:@anthropic-ai/sdk@1.25.0';

import { askPlaceHandler } from './ask_place.ts';
import { chooseModel } from './choose_model.ts';
import { SupabaseLedger } from './question_ledger.ts';

const setup = {
  env: (name: string) => Deno.env.get(name),
  fetch: (url: string, init: RequestInit) => fetch(url, init),
  now: () => Date.now(),
};

Deno.serve(askPlaceHandler({
  ...setup,
  ledger: new SupabaseLedger(setup),
  model: () =>
    chooseModel(
      setup.env,
      // `off`, because its lower levels write questions and answers to the log.
      (apiKey) => new Anthropic({ apiKey, maxRetries: 0, timeout: 20_000, logLevel: 'off' }).messages,
    ),
  background: (work) => EdgeRuntime.waitUntil(work),
}));
