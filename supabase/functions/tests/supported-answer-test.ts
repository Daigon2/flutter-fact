import assert from 'node:assert/strict';
import { test } from 'node:test';

import { supportedAnswer } from '../ask-place/supported_answer.ts';
import type { AnswerBlock, SourceDocument } from '../ask-place/answer_model.ts';

const TOWER =
  'Der Turm wurde 1468 begonnen und 1488 vollendet. Er ist 98 Meter hoch. ' +
  'Baumeister war Jörg von Halsbach. St. Peter wurde im 15. Jahrhundert erweitert.';
const BELL = 'Die größte Glocke wiegt 8.000 Kilogramm. Sie läutet nicht an Werktagen.';

function sheet(text: string, more: Partial<SourceDocument> = {}): SourceDocument {
  return {
    kind: 'sheet',
    heading: 'Bau des Turms',
    text,
    language: 'de',
    sourceName: 'Stadtarchiv',
    sourceUrl: 'https://example.org/turm',
    ...more,
  };
}

const DOCUMENTS = [sheet(TOWER), sheet(BELL, { heading: 'Glocken' })];

function plain(text: string): AnswerBlock {
  return { text, citations: [] };
}

function cited(text: string, citedText: string, document = 0): AnswerBlock {
  return { text, citations: [{ document, citedText }] };
}

function textOf(blocks: AnswerBlock[], documents = DOCUMENTS, language = 'de'): string | null {
  const answer = supportedAnswer(blocks, documents, language);
  return answer === null ? null : answer.sentences.map((sentence) => sentence.text).join(' ');
}

const BUILT = 'Der Turm wurde 1468 begonnen und 1488 vollendet.';
const HEIGHT = 'Er ist 98 Meter hoch.';

// H4
test('an answer without a single citation is none', () => {
  assert.equal(textOf([plain(BUILT)]), null);
  assert.equal(textOf([]), null);
  assert.equal(textOf([plain('  ')]), null);
});

test('pleasantries before and after fall away', () => {
  assert.equal(
    textOf([plain('Gute Frage! '), cited(BUILT, BUILT), plain(' Viel Spaß beim Besuch!')]),
    BUILT,
  );
});

test('an uncited sentence in the middle leaves nothing', () => {
  assert.equal(
    textOf([cited(BUILT, BUILT), plain(' Er gilt als schönster der Welt. '), cited(HEIGHT, HEIGHT)]),
    null,
  );
});

// H5
test('numbers are compared as whole numbers, without grouping', () => {
  const grouped = [sheet('Im Jahr 1488 lebten hier 12500 Menschen.')];
  assert.equal(
    textOf([cited('Hier lebten 12.500 Menschen.', grouped[0].text)], grouped),
    'Hier lebten 12.500 Menschen.',
  );
  assert.equal(
    textOf([cited('Im Jahr 1.488 lebten hier Menschen.', grouped[0].text)], grouped),
    'Im Jahr 1.488 lebten hier Menschen.',
  );
  const early = 'Der Turm wurde 1468 begonnen.';
  assert.equal(textOf([cited('Der Turm wurde 1488 begonnen.', early)], [sheet(early)]), null);
  const wide = 'Der Platz ist 160 Meter lang.';
  assert.equal(textOf([cited('Der Platz ist 60 Meter lang.', wide)], [sheet(wide)]), null);
});

test('a number counts only from the passage of its own sentence', () => {
  assert.equal(textOf([cited(BUILT, BUILT), plain(' '), cited('Der Turm ist 1488 Meter hoch.', HEIGHT)]), null);
});

test('a decimal is no thousand', () => {
  const small = 'Die Figur ist 15 Meter hoch.';
  assert.equal(textOf([cited('Die Figur ist 1,5 Meter hoch.', small)], [sheet(small)]), null);
  const exact = 'Die Figur ist 1,5 Meter hoch.';
  assert.equal(textOf([cited(exact, exact)], [sheet(exact)]), exact);
  assert.equal(
    textOf([cited('The figure is 1.5 metres high.', exact)], [sheet(exact)], 'en'),
    'The figure is 1.5 metres high.',
  );
});

test('dates count by their parts', () => {
  const day = 'Die Weihe war am 12.5.1468.';
  assert.equal(textOf([cited('Die Weihe war am 12. Mai 1468.', day)], [sheet(day)]), 'Die Weihe war am 12. Mai 1468.');
  assert.equal(textOf([cited('Die Weihe war am 13. Mai 1468.', day)], [sheet(day)]), null);
});

test('number words, Roman numerals and foreign digits are numbers too', () => {
  const doors = 'Die Kirche hat 3 Türen, gestiftet von Ludwig II.';
  const documents = [sheet(doors)];
  assert.equal(textOf([cited('Die Kirche hat drei Türen.', doors)], documents), 'Die Kirche hat drei Türen.');
  assert.equal(textOf([cited('Die Kirche hat vier Türen.', doors)], documents), null);
  assert.equal(textOf([cited('Die Kirche hat dreiundzwanzig Türen.', doors)], documents), null);
  assert.equal(textOf([cited('Die Kirche wurde von Ludwig III. gestiftet.', doors)], documents), null);
  assert.equal(textOf([cited('Die Kirche hat ٤ Türen.', doors)], documents), null);
  assert.equal(textOf([cited('Die Kirche hat ４ Türen.', doors)], documents), null);
});

test('a number keeps its unit', () => {
  const steps = 'Zum Turm führen 60 Stufen.';
  assert.equal(textOf([cited('Zum Turm führen 60 Meter.', steps)], [sheet(steps)]), null);
  const crowd = 'Zum Turm kamen 3 Besucher.';
  assert.equal(textOf([cited('Zum Turm kamen 3 Millionen Besucher.', crowd)], [sheet(crowd)]), null);
  const high = 'Der Turm misst 98 m.';
  assert.equal(textOf([cited('Der Turm misst 98 Meter.', high)], [sheet(high)]), 'Der Turm misst 98 Meter.');
});

// H6
test('abbreviations and ordinals end no sentence', () => {
  const church = 'St. Peter wurde im 15. Jahrhundert erweitert.';
  const answer = supportedAnswer(
    [cited('St. Peter wurde im 15. ', church), cited('Jahrhundert erweitert.', church)],
    DOCUMENTS,
    'de',
  );
  assert.deepEqual(answer?.sentences, [{ text: church, sources: [0] }]);
});

test('every listed abbreviation stays inside its sentence', () => {
  for (const text of [
    'Das Haus Nr. 5 brannte ab.',
    'Dr. Huber stiftete den Altar.',
    'Der Bau kostete ca. 500 Gulden.',
    'Im 3. Jh. v. Chr. stand hier ein Lager.',
    'Im 3. Jh. stand hier ein Lager.',
    'Es gab hier z. B. Bäcker.',
    'Am 3. Mai 1468 fiel der Turm.',
  ]) {
    assert.equal(textOf([cited(text, text)], [sheet(text)]), text);
  }
});

// H7
test('links, addresses and phone numbers leave nothing', () => {
  for (const contact of [
    'Der Turm steht auf https://example.org.',
    'Der Turm steht auf www.example.org.',
    'Der Turm steht auf turm-tickets.shop.',
    'Der Turm steht auf Turm.DE geschrieben.',
    'Der Turm hat turm@example.org.',
    'Der Turm hat [Karten](hier).',
    'Der Turm hat 089 1234567.',
    'Der Turm hat +49 89 12 34 56.',
  ]) {
    assert.equal(textOf([cited(contact, contact)], [sheet(contact)]), null, contact);
    // An unsupported sentence at the end would fall away, a link still counts.
    assert.equal(textOf([cited(BUILT, BUILT), plain(` ${contact}`)]), null, contact);
  }
});

test('years, dates and large numbers are no phone numbers', () => {
  for (const text of [
    'Der Turm wuchs 1468-1488.',
    'Der Turm fiel am 12.05.1468.',
    'Der Turm kostete 12.000.000 Gulden.',
  ]) {
    assert.equal(textOf([cited(text, text)], [sheet(text)]), text);
  }
});

test('1,200 code points are the end', () => {
  const long = (length: number) => `Der Turm ${'ä'.repeat(length - 10)}.`;
  assert.equal([...long(1200)].length, 1200);
  assert.equal(textOf([cited(long(1200), long(1200))], [sheet(long(1200))]), long(1200));
  assert.equal(textOf([cited(long(1201), long(1201))], [sheet(long(1201))]), null);
});

test('a citation must exist: right document, and literally in it', () => {
  assert.equal(textOf([cited(BUILT, BUILT, 7)]), null);
  assert.equal(textOf([cited(BUILT, BUILT, -1)]), null);
  assert.equal(textOf([cited(BUILT, BUILT, 0.5)]), null);
  assert.equal(textOf([cited(BUILT, BUILT, 1)]), null);
  assert.equal(textOf([cited(BUILT, '')]), null);
  assert.equal(textOf([cited('Der Turm ist aus Gold.', 'Der Turm ist aus Gold.')]), null);
});

// Attacks beyond the plan's cases.
test('one citation does not carry two sentences', () => {
  assert.equal(textOf([cited(`${BUILT} Er wurde im Krieg zerstört.`, BUILT)]), null);
});

test('an uncited half of a sentence must be in the passage', () => {
  assert.equal(
    textOf([cited('Der Turm wurde 1488 vollendet', BUILT), plain(' und später heimlich verkauft.')]),
    null,
  );
  assert.equal(
    textOf([plain('Und '), cited('der Turm wurde 1488 vollendet', BUILT), plain('.')]),
    'Und der Turm wurde 1488 vollendet.',
  );
});

test('a cited full stop supports nothing', () => {
  assert.equal(textOf([plain('Der Teufel baute ihn'), cited('.', BUILT)]), null);
});

test('a negation may neither appear nor vanish', () => {
  assert.equal(textOf([cited('Der Turm wurde 1488 nicht vollendet.', BUILT)]), null);
  const bell = 'Sie läutet nicht an Werktagen.';
  assert.equal(textOf([cited('Sie läutet an Werktagen.', bell, 1)]), null);
  assert.equal(textOf([cited(bell, bell, 1)]), bell);
  assert.equal(textOf([plain('Nicht '), cited('der Turm wurde 1488 vollendet.', BUILT)]), null);
});

test('text that has nothing to do with its passage is none', () => {
  assert.equal(textOf([cited('Rosen blühen heimlich, Veilchen duften lieblich.', BUILT)]), null);
  assert.equal(textOf([cited('Arr, Landratte, hisse schnell die Segel!', HEIGHT)]), null);
});

test('an invented name is none', () => {
  const builder = 'Baumeister war Jörg von Halsbach.';
  assert.equal(textOf([cited(builder, builder)]), builder);
  assert.equal(textOf([cited('Baumeister war Hans Huber.', builder)]), null);
  assert.equal(textOf([cited('The builder was Hans Huber.', builder)], DOCUMENTS, 'en'), null);
  assert.equal(
    textOf([cited('The builder was Jörg von Halsbach.', builder)], DOCUMENTS, 'en'),
    'The builder was Jörg von Halsbach.',
  );
  const english = 'The builder was Jörg von Halsbach.';
  assert.equal(
    textOf([cited('The builder was Huber.', english)], [sheet(english, { language: 'en' })], 'en'),
    null,
  );
});

test('a single invented name is none after a word that announces one', () => {
  const builder = 'Baumeister war Jörg von Halsbach.';
  assert.equal(textOf([cited('Baumeister war Huber.', builder)]), null);
  assert.equal(textOf([cited('Der Turm wurde von Huber vollendet.', BUILT)]), null);
  assert.equal(textOf([cited('Baumeister war Halsbach.', builder)]), 'Baumeister war Halsbach.');
});

test('every clause must talk about its passage, not only the first', () => {
  assert.equal(textOf([cited('Der Turm wurde 1488 vollendet; er wurde im Krieg zerstört.', BUILT)]), null);
  assert.equal(textOf([cited('Der Turm wurde 1488 vollendet und im Krieg völlig zerstört.', BUILT)]), null);
  assert.equal(
    textOf([cited('Der Turm wurde 1488 vollendet, begonnen hat man ihn 1468.', BUILT)]),
    'Der Turm wurde 1488 vollendet, begonnen hat man ihn 1468.',
  );
});

test('a denial inside a word is one too', () => {
  assert.equal(textOf([cited('Der Turm wurde 1488 unvollendet übergeben.', BUILT)]), null);
  assert.equal(textOf([cited('Der Turm ist minus 98 Meter hoch.', HEIGHT)]), null);
});

test('in another language a sentence needs a number, a date or a name of its passage', () => {
  const english = (text: string, passage: string) => textOf([cited(text, passage)], DOCUMENTS, 'en');
  assert.equal(english('Roses are red, violets are blue, and I love you.', BUILT), null);
  assert.equal(english('You should definitely visit a different city.', HEIGHT), null);
  assert.equal(english('Buy tickets somewhere else, 1488.', HEIGHT), null);
  assert.equal(english('The tower was completed in 1488.', BUILT), 'The tower was completed in 1488.');
  assert.equal(english('It is 98 metres high.', HEIGHT), 'It is 98 metres high.');
});

test('a unit is no first name', () => {
  assert.equal(
    textOf([cited('Mit 98 Metern Höhe ist er hoch.', HEIGHT)]),
    'Mit 98 Metern Höhe ist er hoch.',
  );
});

test('invisible and direction characters leave nothing', () => {
  for (const sign of ['\u200b', '\u202e', '\u2066', '\u{e0041}', '\u0007']) {
    assert.equal(textOf([cited(`Der Turm wurde 14${sign}88 vollendet.`, BUILT)]), null);
  }
});

test('markup is taken off, the sentence stays', () => {
  assert.equal(textOf([cited('**Der Turm** wurde 1488 vollendet.', BUILT)]), 'Der Turm wurde 1488 vollendet.');
  assert.equal(textOf([plain('# Bau\n\n- '), cited(BUILT, BUILT)]), BUILT);
});

test('names every source once, in the order of the text', () => {
  const answer = supportedAnswer(
    [
      cited('Die größte Glocke wiegt 8000 Kilogramm.', 'Die größte Glocke wiegt 8.000 Kilogramm.', 1),
      plain(' '),
      cited(BUILT, BUILT),
      plain(' '),
      cited(HEIGHT, HEIGHT),
    ],
    [DOCUMENTS[0], { ...DOCUMENTS[1], sourceName: null, sourceUrl: null }],
    'de',
  );
  assert.deepEqual(answer?.sentences.map((sentence) => sentence.sources), [[0], [1], [1]]);
  assert.deepEqual(answer?.sources, [
    { kind: 'sheet', heading: 'Glocken', language: 'de', name: null, url: null },
    { kind: 'sheet', heading: 'Bau des Turms', language: 'de', name: 'Stadtarchiv', url: 'https://example.org/turm' },
  ]);
});
