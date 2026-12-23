import type { AnswerModel, ModelAnswer, ModelRequest } from './answer_model.ts';
import { AnthropicModel, type MessagesClient } from './anthropic_model.ts';
import { sentencesOf } from './answer_words.ts';

/** The addresses of the local stack, from outside and from inside its network. */
const OWN_MACHINE = ['127.0.0.1', 'localhost', 'kong'];

/** `null` without a key: place questions then take a break. */
export function chooseModel(
  env: (name: string) => string | undefined,
  clientFor: (apiKey: string) => MessagesClient,
): AnswerModel | null {
  if (env('ASK_PLACE_FIXED_ANSWER') === 'true') {
    return isOwnMachine(env('SUPABASE_URL')) ? new FixedModel() : null;
  }
  const key = env('ANTHROPIC_API_KEY')?.trim();
  return key ? new AnthropicModel(clientFor(key)) : null;
}

function isOwnMachine(address: string | undefined): boolean {
  try {
    const { protocol, hostname } = new URL(address ?? '');
    return protocol === 'http:' && OWN_MACHINE.includes(hostname);
  } catch {
    return false;
  }
}

/**
 * Stands in for the provider on the local stack: quotes the first sentence of
 * the last document. A question with `[ohne Beleg]` gets an answer without one.
 */
class FixedModel implements AnswerModel {
  answer({ documents, question }: ModelRequest): Promise<ModelAnswer> {
    const { text, language } = documents.at(-1)!;
    const sentence = sentencesOf(text, language)[0];
    return Promise.resolve({
      blocks: [{
        text: sentence,
        citations: question.includes('[ohne Beleg]') ? [] : [{ document: documents.length - 1, citedText: sentence }],
      }],
      inputTokens: 0,
      outputTokens: 0,
    });
  }
}
