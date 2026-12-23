/**
 * Keeps of an answer what our own texts support, or nothing at all.
 *
 * A request to the model to stay with the texts is no guarantee, this is one.
 * It cannot read, though: it sees whether a sentence is cited, whether numbers,
 * units, names and denials match the cited passage, and whether both talk about
 * the same thing. A wrong word that is none of these slips through. How often
 * that happens has to be measured with real answers (P130c), and the limits
 * below are set there, never loosened without a measurement.
 *
 * In doubt there is no answer. The person then keeps the question.
 */

import type { AnswerBlock, SourceDocument } from './answer_model.ts';
import {
  amountsOf,
  announcesName,
  clausesOf,
  denies,
  deniesInside,
  isAmount,
  isHarmless,
  isSameWord,
  sentencesOf,
  wordsOf,
} from './answer_words.ts';
import type { Amount, Word } from './answer_words.ts';

export interface SupportedAnswer {
  sentences: { text: string; sources: number[] }[];
  sources: AnswerSource[];
}

export interface AnswerSource {
  kind: SourceDocument['kind'];
  heading: string;
  /** Of the heading, which the app does not translate. */
  language: string;
  name: string | null;
  url: string | null;
}

export const MAX_ANSWER_CODE_POINTS = 1200;

/** How much of a sentence must occur in its passages, if both are in one language. */
const MIN_SHARED_WORDS = 1 / 3;

/** Shorter words say little about the subject. */
const MIN_CONTENT_LETTERS = 4;

export function supportedAnswer(
  blocks: AnswerBlock[],
  documents: SourceDocument[],
  language: string,
): SupportedAnswer | null {
  if (!blocks.every((block) => block.citations.every((citation) => exists(citation, documents)))) {
    return null;
  }
  const answer = withoutMarkup(blocks);
  if ([...answer.text].length > MAX_ANSWER_CODE_POINTS || hasForbidden(answer.text)) {
    return null;
  }

  const kept: { text: string; documents: number[] }[] = [];
  let gap = false;
  let start = 0;
  for (const text of sentencesOf(answer.text, language)) {
    const owners = answer.owners.slice(start, start + text.length);
    start += text.length;
    if (!/[\p{L}\p{N}]/u.test(text)) {
      continue;
    }
    const own = [...blocksWithin(text, owners)].filter(
      (index) => blocks[index].citations.length > 0 && isWithin(index, text, owners, answer),
    );
    if (own.length === 0) {
      gap = kept.length > 0;
      continue;
    }
    const citations = own.flatMap((index) => blocks[index].citations);
    const free = wordsOf(text).filter((word) =>
      [...word.text].some((_, at) => !own.includes(owners[word.start + at])),
    );
    if (gap || !fits(text, free, citations, documents, language)) {
      return null;
    }
    kept.push({
      text: text.trim().replace(/\s+/g, ' '),
      documents: [...new Set(citations.map((citation) => citation.document))],
    });
  }
  return kept.length === 0 ? null : withSources(kept, documents);
}

type Citation = AnswerBlock['citations'][number];

/** The provider counts characters in its own way, so the passage is looked up by its words. */
function exists({ document, citedText }: Citation, documents: SourceDocument[]): boolean {
  return citedText.trim() !== '' && documents[document]?.text.includes(citedText.trim()) === true;
}

interface OwnedText {
  text: string;
  /** For every UTF-16 unit the block it comes from. */
  owners: number[];
}

/** The app shows plain text, so stars and list marks would stand there as they are. */
function withoutMarkup(blocks: AnswerBlock[]): OwnedText {
  const whole = blocks.map((block) => block.text).join('');
  const owners = blocks.flatMap((block, index) => Array<number>(block.text.length).fill(index));
  const answer: OwnedText = { text: '', owners: [] };
  let from = 0;
  const keep = (to: number) => {
    answer.text += whole.slice(from, to);
    answer.owners.push(...owners.slice(from, to));
  };
  for (const mark of whole.matchAll(/^[ \t]*(?:#{1,6}|[-•*+>])[ \t]+|[*`\u00ad]+|__+/gmu)) {
    keep(mark.index);
    from = mark.index + mark[0].length;
  }
  keep(whole.length);
  return answer;
}

/** Links, addresses, phone numbers, tags and characters nobody sees. */
function hasForbidden(source: string): boolean {
  const text = source.normalize('NFKC');
  return (
    /[\p{Cf}\p{Co}\p{Cn}]|(?!\n)\p{Cc}/u.test(source) ||
    /:\/\/|www\.|\]\(|@|<\/?[a-z!]/iu.test(text) ||
    /[\p{L}\d-]{2,}\.(?:[a-z]{2,}|(?:DE|COM|ORG|NET|INFO|EU|AT|CH|IO|APP|SHOP|LY)\b)/u.test(text) ||
    /\d(?:[\s()./+-]*\d){7,}/u.test(
      text
        .replace(/(?<!\d)\d{1,2}\.\s?\d{1,2}\.\s?\d{4}(?!\d)/gu, ' x ')
        .replace(/(?<!\d)\d{4}\s*[-–/]\s*\d{4}(?!\d)/gu, ' x ')
        .replace(/(?<![\d.])\d{1,3}(?:\.\d{3})+(?![\d.]\d)/gu, ' x '),
    )
  );
}

const isSign = (character: string): boolean => /[\p{L}\p{N}]/u.test(character);

function blocksWithin(text: string, owners: number[]): Set<number> {
  return new Set(owners.filter((_, at) => isSign(text[at])));
}

/** A citation says nothing about which of two sentences in its block it means. */
function isWithin(index: number, text: string, owners: number[], answer: OwnedText): boolean {
  const count = (part: string, of: number[]) =>
    of.reduce((sum, owner, at) => sum + (owner === index && isSign(part[at]) ? 1 : 0), 0);
  return count(text, owners) === count(answer.text, answer.owners);
}

function fits(
  text: string,
  free: Word[],
  citations: Citation[],
  documents: SourceDocument[],
  language: string,
): boolean {
  const passages = citations.map((citation) => citation.citedText);
  const known = passages.flatMap((passage) => wordsOf(passage).map((word) => word.text));
  const isKnown = (word: string) =>
    isHarmless(word) || isAmount(word) || known.some((other) => isSameWord(word, other));
  const oneLanguage = citations.every((citation) => sameLanguage(documents[citation.document].language, language));
  return (
    amountsFit(text, passages) &&
    denialsFit(text, passages) &&
    free.every((word) => isKnown(word.text)) &&
    namesFit(text, isKnown, language, oneLanguage) &&
    (oneLanguage ? subjectFits(text, known) : hasAnchor(text, known))
  );
}

function sameLanguage(one: string, other: string): boolean {
  return one.slice(0, 2).toLowerCase() === other.slice(0, 2).toLowerCase();
}

function amountsFit(text: string, passages: string[]): boolean {
  const wanted = amountsOf(text);
  if (wanted === null) {
    return false;
  }
  const given = passages.flatMap((passage): Amount[] => amountsOf(passage) ?? []);
  return wanted.every((amount) =>
    given.some((other) => other.value === amount.value && (amount.unit === null || other.unit === amount.unit)),
  );
}

/** `not` must come from a passage, and it must not get lost on the way. */
function denialsFit(text: string, passages: string[]): boolean {
  return denies(text) ? passages.some(denies) : !passages.every(denies);
}

/**
 * Two capitals in a row are a name in both languages, in English even one is.
 * Translated names count by their last word: `Duke Albrecht` for `Herzog Albrecht`.
 */
function namesFit(
  text: string,
  isKnown: (word: string) => boolean,
  language: string,
  oneLanguage: boolean,
): boolean {
  const words = wordsOf(text);
  const runs: Word[][] = [];
  let end = -1;
  for (const [index, word] of words.entries()) {
    const capital = /^\p{Lu}/u.test(word.text) && !isAmount(word.text) && !(index === 0 && isHarmless(word.text));
    if (capital) {
      if (end >= 0 && /^[\s.-]*$/u.test(text.slice(end, word.start))) {
        runs.at(-1)!.push(word);
      } else {
        runs.push([word]);
      }
    }
    end = capital ? word.start + word.text.length : -1;
  }
  return runs.every((run) => {
    const inside = run.filter((word) => word !== words[0]);
    if (run.length === 1) {
      const before = words[words.indexOf(run[0]) - 1];
      const isName = sameLanguage(language, 'en') || (before !== undefined && announcesName(before.text));
      return !(oneLanguage && isName) || inside.every((word) => isKnown(word.text));
    }
    return oneLanguage ? inside.every((word) => isKnown(word.text)) : isKnown(run.at(-1)!.text);
  });
}

/** Catches the poem that cites a passage it has nothing to do with. */
function subjectFits(text: string, known: string[]): boolean {
  const content = contentOf(text);
  const shared = (words: string[]) => words.filter((word) => known.some((other) => isSameWord(word, other))).length;
  return (
    shared(content) >= content.length * MIN_SHARED_WORDS &&
    clausesOf(text).every((clause) => {
      const words = contentOf(clause);
      return words.length < 2 || shared(words) > 0 || (amountsOf(clause) ?? []).length > 0;
    }) &&
    !content.some((word) => deniesInside(word, known))
  );
}

/**
 * Words cannot be compared across languages. What stays the same are numbers,
 * dates and names, all of them checked already, so a sentence must have one.
 */
function hasAnchor(text: string, known: string[]): boolean {
  return (
    (amountsOf(text) ?? []).length > 0 ||
    contentOf(text).some((word) => /^\p{Lu}/u.test(word) && known.some((other) => isSameWord(word, other)))
  );
}

function contentOf(text: string): string[] {
  return wordsOf(text)
    .map((word) => word.text)
    .filter((word) => word.length >= MIN_CONTENT_LETTERS && !isHarmless(word) && !isAmount(word));
}

function withSources(
  kept: { text: string; documents: number[] }[],
  documents: SourceDocument[],
): SupportedAnswer {
  const sources: AnswerSource[] = [];
  const positions = new Map<string, number>();
  const positionOf = (index: number): number => {
    const { kind, heading, language, sourceName, sourceUrl } = documents[index];
    const source: AnswerSource = { kind, heading, language, name: sourceName, url: sourceUrl };
    const key = JSON.stringify(source);
    if (!positions.has(key)) {
      positions.set(key, sources.push(source) - 1);
    }
    return positions.get(key)!;
  };
  const sentences = kept.map((sentence) => ({
    text: sentence.text,
    sources: [...new Set(sentence.documents.map(positionOf))],
  }));
  return { sentences, sources };
}
