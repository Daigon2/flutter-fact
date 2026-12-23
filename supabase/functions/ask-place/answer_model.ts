/** What `ask-place` needs from an AI, whoever provides it. */

/** One of our own reviewed texts. Only these may support an answer. */
export interface SourceDocument {
  kind: 'fact' | 'sheet';
  heading: string;
  text: string;
  language: string;
  sourceName: string | null;
  sourceUrl: string | null;
}

/** A piece of the answer with the passages it is taken from. */
export interface AnswerBlock {
  text: string;
  citations: Citation[];
}

export interface Citation {
  /** Position in the list of documents that was sent. */
  document: number;
  /** The passage, word for word. */
  citedText: string;
}

/** The question before this one, as the device tells it. Nothing vouches for it. */
export interface PreviousPair {
  question: string;
  answer: string;
}

export interface ModelRequest {
  model: string;
  maxOutputTokens: number;
  documents: SourceDocument[];
  question: string;
  previous: PreviousPair | null;
  /** `de` or `en`. */
  language: string;
}

export interface ModelAnswer {
  /** Empty unless the model finished on its own. */
  blocks: AnswerBlock[];
  /** `null` if the provider did not say. The ledger then books the maximum. */
  inputTokens: number | null;
  outputTokens: number | null;
}

/**
 * - `blocked`: the provider refuses us, asking again changes nothing.
 * - `failed`: it reported an error and charges nothing.
 * - `unknown`: nobody knows whether it answered and charged.
 */
export type ModelTrouble = 'blocked' | 'failed' | 'unknown';

/** Carries no cause on purpose: a message could hold the question. */
export class ModelFailure extends Error {
  readonly trouble: ModelTrouble;

  constructor(trouble: ModelTrouble) {
    super(trouble);
    this.trouble = trouble;
  }
}

export interface AnswerModel {
  /** Asks exactly once. Throws nothing but `ModelFailure`. */
  answer(request: ModelRequest): Promise<ModelAnswer>;
}
