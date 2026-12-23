/**
 * What `supported_answer.ts` has to know about German and English: where a
 * sentence ends, which words carry a number, which ones deny something.
 *
 * All lists err to the safe side. A word missing here costs a good answer, it
 * never lets a bad one through.
 */

const set = (words: string): Set<string> => new Set(words.split(/\s+/));

/** Never end a sentence, whatever follows. */
const TITLES = set('st nr dr prof hl ca bzw geb gest mr mrs ms str art inkl max min sog evtl ggf vs approx');

/** Can end a sentence. They do when a capital follows. */
const TAILS = set('chr jh jhd jhdt usw etc bc ad');

/** What an ordinal like `15.` belongs to although it starts with a capital. */
const AFTER_ORDINAL =
  /^(?:Jahrhundert|Jahrtausend|Jh|Stock|Etage|Obergeschoss|Weltkrieg|Kreuzzug|Bezirk|Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember)/u;

/** Cuts `text` into sentences. Joined together they are `text` again. */
export function sentencesOf(text: string, language: string): string[] {
  const sentences: string[] = [];
  for (const { segment } of new Intl.Segmenter(language, { granularity: 'sentence' }).segment(text)) {
    const before = sentences.at(-1);
    if (before !== undefined && belongsTogether(before, segment)) {
      sentences[sentences.length - 1] = before + segment;
    } else {
      sentences.push(segment);
    }
  }
  return sentences;
}

function belongsTogether(before: string, after: string): boolean {
  if (/\n\s*$/.test(before)) {
    return false;
  }
  if (/(?:^|[^\d.,])\d{1,3}\.\s*$/.test(before)) {
    return /^\p{Ll}/u.test(after) || AFTER_ORDINAL.test(after);
  }
  const last = /(\p{L}+)\.\s*$/u.exec(before)?.[1].toLowerCase();
  if (last === undefined) {
    return false;
  }
  return last.length === 1 || TITLES.has(last) || (TAILS.has(last) && /^\p{Ll}/u.test(after));
}

/** Lower case without accents, so that `Türme` meets `Turm`. */
export function fold(word: string): string {
  return word.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replaceAll('ß', 'ss');
}

export interface Word {
  text: string;
  start: number;
}

export function wordsOf(text: string): Word[] {
  return [...text.matchAll(/\p{L}[\p{L}\p{M}]*(?:['’]\p{L}+)?/gu)].map((match) => ({
    text: match[0],
    start: match.index,
  }));
}

/** The same word in another form. Seven tenths of it must agree. */
export function isSameWord(a: string, b: string): boolean {
  const [one, two] = [fold(a), fold(b)];
  if (one === two) {
    return true;
  }
  let common = 0;
  while (common < one.length && common < two.length && one[common] === two[common]) {
    common++;
  }
  return common >= 4 && common >= 0.7 * Math.max(one.length, two.length);
}

/** Words that claim nothing on their own. Denials are deliberately absent. */
const HARMLESS = set(
  `der die das den dem des ein eine einen einem einer eines dieser diese dieses diesen diesem und oder aber auch
  sowie denn doch er sie es ihn ihm ihr ihre ihren ihrem ihrer ihres sein seine seinen seinem seiner seines sich man
  wir ist sind war waren wird werden wurde wurden worden hat haben hatte hatten im in am an auf aus bei bis durch fur
  gegen mit nach seit um unter uber vom von vor wahrend zu zum zur zwischen als wie so da dort hier dabei damit dann
  danach daraus darin davor dazu also noch schon etwa rund laut wo wann was wer welche welcher welches dass ob wenn
  the a an this that these those and or but also as it its he she him his her they them their we is are was were be
  been has have had in on at of to for from by with about after before during between into over under up out then
  there here when where which who whom whose what how so than around according`,
);

export function isHarmless(word: string): boolean {
  return HARMLESS.has(fold(word));
}

const DENIALS =
  /^(?:nicht|kein(?:e[mnrs]?)?|nie|niemals|niemand(?:em|en)?|nirgends|nirgendwo|nichts|weder|ohne|kaum|not|no|never|none|nobody|nothing|nowhere|neither|nor|without|hardly|cannot|minus|\p{L}+n['’]t)$/u;

export function denies(text: string): boolean {
  return wordsOf(text).some((word) => DENIALS.test(word.text.toLowerCase()));
}

/** `unvollendet` for `vollendet`: the denial sits inside the word. */
export function deniesInside(word: string, known: string[]): boolean {
  const rest = /^(?:un|in|im|ir|dis|miss|non)(.{4,})$/.exec(fold(word))?.[1];
  return rest !== undefined && !known.some((other) => isSameWord(word, other)) &&
    known.some((other) => isSameWord(rest, other));
}

const NAMING = set('von vom durch war hiess heisst namens genannt laut nach');

/** What follows with a capital is a name, or a noun without its article. */
export function announcesName(word: string): boolean {
  return NAMING.has(fold(word));
}

/** Where one claim ends and the next may begin. */
export function clausesOf(text: string): string[] {
  return text.split(/[;:,()–—]|(?<!\p{L})(?:und|aber|sowie|während|and|but|while|whereas)(?!\p{L})/iu);
}

/** A number, month or weekday. `unit` is what it counts, if that is a measure. */
export interface Amount {
  value: string;
  unit: string | null;
}

const UNITS: Record<string, Set<string>> = {
  metre: set('m meter metern meters metre metres'),
  kilometre: set('km kilometer kilometern kilometers kilometre kilometres'),
  centimetre: set('cm zentimeter zentimetern centimeter centimeters centimetre centimetres'),
  millimetre: set('mm millimeter millimetern millimeters millimetre millimetres'),
  foot: set('fuss feet foot ft'),
  kilogram: set('kg kilo kilogramm kilogram kilograms kilogramme kilogrammes'),
  gram: set('g gramm gram grams'),
  tonne: set('t tonne tonnen ton tons tonnes'),
  litre: set('l liter litern liters litre litres'),
  hectare: set('ha hektar hectare hectares'),
  percent: set('% prozent percent'),
  degree: set('° grad degree degrees'),
  euro: set('€ euro euros eur'),
  mark: set('mark dm'),
  guilder: set('gulden guilder guilders florin florins'),
  second: set('sekunde sekunden seconds'),
  minute: set('minute minuten minutes'),
  hour: set('stunde stunden hour hours'),
  day: set('tag tage tagen day days'),
  week: set('woche wochen week weeks'),
  month: set('monat monate monaten month months'),
  year: set('jahr jahre jahren year years'),
  century: set('jahrhundert jahrhunderte jahrhunderten jahrhunderts jh jhd century centuries'),
  step: set('stufe stufen step steps'),
  floor: set('stock stockwerk stockwerke stockwerken etage etagen geschoss geschosse floor floors storey storeys'),
  thousand: set('tausend thousand'),
  million: set('million millionen millions mio'),
  milliard: set('milliarde milliarden mrd'),
};

function unitOf(word: string): string | null {
  const folded = fold(word);
  return Object.keys(UNITS).find((unit) => UNITS[unit].has(folded)) ?? null;
}

const MONTHS = [
  'januar january janner', 'februar february', 'marz march', 'april', 'mai may', 'juni june', 'juli july', 'august',
  'september', 'oktober october', 'november', 'dezember december',
].map(set);

const WEEKDAYS = [
  'montag montags monday mondays', 'dienstag dienstags tuesday tuesdays', 'mittwoch mittwochs wednesday wednesdays',
  'donnerstag donnerstags thursday thursdays', 'freitag freitags friday fridays',
  'samstag samstags sonnabend saturday saturdays', 'sonntag sonntags sunday sundays',
].map(set);

const SMALL: Record<string, number> = {
  zwei: 2, two: 2, zweite: 2, second: 2, drei: 3, three: 3, dritte: 3, third: 3, vier: 4, four: 4, vierte: 4,
  fourth: 4, funf: 5, five: 5, funfte: 5, fifth: 5, sechs: 6, six: 6, sechste: 6, sixth: 6, sieben: 7, seven: 7,
  siebte: 7, seventh: 7, acht: 8, eight: 8, achte: 8, eighth: 8, neun: 9, nine: 9, neunte: 9, ninth: 9, zehn: 10,
  ten: 10, zehnte: 10, tenth: 10, elf: 11, eleven: 11, elfte: 11, eleventh: 11, zwolf: 12, twelve: 12, zwolfte: 12,
  twelfth: 12, dutzend: 12, dozen: 12, dreizehn: 13, thirteen: 13, vierzehn: 14, fourteen: 14, funfzehn: 15,
  fifteen: 15, sechzehn: 16, sixteen: 16, siebzehn: 17, seventeen: 17, achtzehn: 18, eighteen: 18, neunzehn: 19,
  nineteen: 19, zwanzig: 20, twenty: 20, dreissig: 30, thirty: 30, vierzig: 40, forty: 40, funfzig: 50, fifty: 50,
  sechzig: 60, sixty: 60, siebzig: 70, seventy: 70, achtzig: 80, eighty: 80, neunzig: 90, ninety: 90, hundert: 100,
  hundred: 100, hunderte: 100, hundreds: 100, tausend: 1000, thousand: 1000, tausende: 1000, thousands: 1000,
  million: 1e6, millionen: 1e6, millions: 1e6, milliarde: 1e9, milliarden: 1e9, billion: 1e9, billions: 1e9,
};

/** `ein` and `one` are left out, they are articles most of the time. */
function numberWord(word: string): number | null {
  const folded = fold(word);
  const plain = SMALL[folded] ?? SMALL[folded.replace(/[mnrs]$/, '')];
  if (plain !== undefined) {
    return plain;
  }
  for (const [name, factor] of [['tausend', 1000], ['hundert', 100]] as const) {
    const at = folded.indexOf(name);
    if (at >= 0) {
      const left = part(folded.slice(0, at));
      const right = part(folded.slice(at + name.length).replace(/^und/, ''));
      return left === null || right === null ? null : (left || 1) * factor + right;
    }
  }
  const joined = /^(.+)und(.+)$/.exec(folded);
  if (joined !== null) {
    const [ones, tens] = [part(joined[1]), part(joined[2])];
    return ones !== null && tens !== null && ones > 0 && ones < 10 && tens >= 20 && tens % 10 === 0
      ? ones + tens
      : null;
  }
  return null;
}

function part(word: string): number | null {
  if (word === '') {
    return 0;
  }
  return word === 'ein' || word === 'eins' ? 1 : numberWord(word);
}

const NUMBER =
  /(\d{1,2})\.(\d{1,2})\.(\d{2,4})?(?!\d)|(\d{1,3}(?:[.,'’]\d{3})+)(?![\d])|(\d+)[.,](\d+)|(\d+)/gu;
const ROMAN = /(?<![\p{L}\d])(?:[IVXLCDM]{2,}|[VX])(?![\p{L}\d])/gu;

/** Everything in `text` that can be counted, or `null` if some of it cannot be read. */
export function amountsOf(source: string): Amount[] | null {
  const text = source
    .replace(/(\d)[\u00a0\u2009\u202f](?=\d{3}(?!\d))/gu, '$1’')
    .replace(/(?<=\p{L})[²³]/gu, '')
    .normalize('NFKC');
  if (/[²³¹\u2070-\u209f\p{No}]/u.test(source.replace(/(?<=\p{L})[²³]/gu, '')) || /(?![0-9])\p{Nd}/u.test(text)) {
    return null;
  }
  const amounts: Amount[] = [];
  const add = (value: string | number, end: number) =>
    amounts.push({ value: String(value), unit: unitAfter(text.slice(end)) });
  for (const match of text.matchAll(NUMBER)) {
    const end = match.index + match[0].length;
    const [, day, month, year, grouped, whole, fraction, simple] = match;
    if (day !== undefined) {
      amounts.push({ value: `month ${Number(month)}`, unit: null });
      for (const piece of [day, month, year].filter((piece) => piece !== undefined)) {
        amounts.push({ value: String(BigInt(piece)), unit: null });
      }
    } else if (grouped !== undefined) {
      add(String(BigInt(grouped.replace(/\D/g, ''))), end);
    } else if (whole !== undefined) {
      const rest = fraction.replace(/0+$/, '');
      add(`${BigInt(whole)}${rest === '' ? '' : `.${rest}`}`, end);
    } else {
      add(String(BigInt(simple)), end);
    }
  }
  for (const match of text.matchAll(ROMAN)) {
    amounts.push({ value: `roman ${match[0]}`, unit: null });
  }
  for (const word of wordsOf(text)) {
    const number = numberWord(word.text);
    if (number !== null) {
      add(number, word.start + word.text.length);
    }
    for (const [name, table] of [['month', MONTHS], ['weekday', WEEKDAYS]] as const) {
      const at = table.findIndex((names) => names.has(fold(word.text)));
      if (at >= 0 && /^\p{Lu}/u.test(word.text)) {
        amounts.push({ value: `${name} ${at + 1}`, unit: null });
      }
    }
  }
  return amounts;
}

function unitAfter(rest: string): string | null {
  const range = /^\s*(?:bis|to|und|and|oder|or|[-–/x×])\s*\d[\d.,]*(.*)$/su.exec(rest);
  const next = /^[\s-]*(\p{L}+|[%€°])/u.exec(range?.[1] ?? rest);
  return next === null ? null : unitOf(next[1]);
}

/** Whether a word is judged by `amountsOf` and not as a word. */
export function isAmount(word: string): boolean {
  return numberWord(word) !== null || unitOf(word) !== null ||
    [...MONTHS, ...WEEKDAYS].some((names) => names.has(fold(word)));
}
