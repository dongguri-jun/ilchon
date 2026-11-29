/**
 * Vectors for the rules of the 12 words: how typed or pasted text is normalized and what the restore screen
 * reports about it (src/lib/seed), and which text is an identity (@scure/bip39, English list). Every function
 * takes the same texts. The first cases of each group come from scripts/check-seed.ts.
 *
 * validate: true only for exactly 12 words with a right checksum, the words `secretFromMnemonic` accepts.
 * A BIP-39 phrase of another length is false.
 *
 * checksumOk: false only for exactly 12 listed words whose checksum is wrong. Any other text is true:
 * `wordProblems` reports a wrong word count and unlisted words.
 */
import { mnemonicToEntropy, validateMnemonic } from '@scure/bip39'
import { wordlist } from '@scure/bip39/wordlists/english.js'
import { normalizeWords, wordProblems } from '../../src/lib/seed'
import { type CaseSpec, defineFunction, type VectorFile } from './kit'

const isTwelve = (normalized: string) => normalized.split(' ').length === 12

function validate(text: string): boolean {
  const normalized = normalizeWords(text)
  return isTwelve(normalized) && validateMnemonic(normalized, wordlist)
}

function checksumOk(text: string): boolean {
  const normalized = normalizeWords(text)
  if (!isTwelve(normalized)) return true
  try {
    mnemonicToEntropy(normalized, wordlist)
  } catch (e) {
    return !(e instanceof Error && e.message === 'Invalid checksum')
  }
  return true
}

// The words of the first NIP-06 test vector.
const WORDS = 'leader monkey parrot ring guide accident before fence cannon height naive bean'
const W = WORDS.split(' ')
const withWord = (index: number, word: string) => W.map((w, i) => (i === index ? word : w)).join(' ')
const numbered = (mark: (n: number, word: string) => string, separator: string) => W.map((w, i) => mark(i + 1, w)).join(separator)
// The last of 12 words holds 7 bits of entropy then 4 of checksum: flipping its lowest bit changes the checksum only.
const WRONG_CHECKSUM = withWord(11, wordlist[wordlist.indexOf(W[11]) ^ 1])

const AFTER_FIRST = 'fold: U+00A8 after the first word'
const INSIDE_FIRST = 'fold: U+00A8 inside the first word'
const AFTER_LAST = 'fold: U+00A8 after the last word'

const TEXTS: Array<[string, string]> = [
  ['S-3: upper case, a line break, an ideographic space and spaces around', '  LEADER monkey\nparrot　ring guide accident before fence cannon height naive BEAN '],
  ['S-3: tabs, CRLF and a double space', 'leader\tmonkey\r\nparrot ring  guide accident before fence cannon height naive bean'],
  ['S-4: "1. leader" in one line', numbered((n, w) => `${n}. ${w}`, ' ')],
  ['S-4: "1.leader" on separate lines', numbered((n, w) => `${n}.${w}`, '\n')],
  ['S-4: "1) leader" in one line', numbered((n, w) => `${n}) ${w}`, ' ')],
  ['S-6: the first 11 words', W.slice(0, 11).join(' ')],
  ['S-6: an unlisted first word', withWord(0, 'leeder')],
  ['S-6: list numbers are dropped before positions are counted', `1. ${W.slice(0, 4).join(' ')} xyz ${W.slice(4, 10).join(' ')} 2abc`],
  ['S-6: only spaces', '  '],
  ['S-8: a word still being typed', 'abandon abil'],
  ['S-8: a finished unlisted word', 'abandon abil '],
  ['S-8: the next word has started', 'abandon abil zoo'],
  ['S-8: several finished unlisted words', 'qqq abandon xyz zoo '],
  ['S-8: 12 listed words and a trailing space', `${WORDS} `],
  ['fold: full-width small letters', withWord(0, 'ｌｅａｄｅｒ')],
  ['fold: mathematical bold letters', withWord(0, '𝐥𝐞𝐚𝐝𝐞𝐫')],
  ['fold: the Kelvin sign for k', withWord(1, 'monKey')],
  [AFTER_FIRST, withWord(0, 'leader¨')],
  [INSIDE_FIRST, withWord(0, 'lead¨er')],
  [AFTER_LAST, withWord(11, 'bean¨')],
  ['checksum: another last word with the same entropy bits', WRONG_CHECKSUM],
  ['24 words: the BIP-39 vector of 32 zero bytes', `${'abandon '.repeat(23)}art`],
  ['24 words: the BIP-39 vector of 32 bytes 0xff', `${'zoo '.repeat(23)}vote`],
  ['11 words: one word short', W.slice(1).join(' ')],
]

const CASES = TEXTS.map(([name, text]): CaseSpec => [name, [text]])

/**
 * U+00A8 has a compatibility decomposition with a space in it. The rules fold only the characters whose
 * decomposition is all ASCII, so it stays in its word and the text stays 12 words, one of them unlisted.
 */
const KEPT_DIAERESIS: Array<[name: string, text: string, unknownPosition: number]> = [
  [AFTER_FIRST, 'leader¨ monkey parrot ring guide accident before fence cannon height naive bean', 1],
  [INSIDE_FIRST, 'lead¨er monkey parrot ring guide accident before fence cannon height naive bean', 1],
  [AFTER_LAST, 'leader monkey parrot ring guide accident before fence cannon height naive bean¨', 12],
]

const corrected = (expected: (text: string, unknownPosition: number) => unknown) =>
  Object.fromEntries(KEPT_DIAERESIS.map(([name, text, position]) => [name, { corrected: 'O-7', expected: expected(text, position) }]))

export function identityVectors(): VectorFile {
  return {
    module: 'identity',
    constants: {},
    functions: {
      normalizeWords: defineFunction(['text'], normalizeWords, CASES, { expectedOverride: corrected((text) => text) }),
      wordProblems: defineFunction(['text'], wordProblems, CASES, {
        expectedOverride: corrected((_, position) => ({ count: 12, unknown: [position] })),
      }),
      validate: defineFunction(['text'], validate, CASES),
      checksumOk: defineFunction(['text'], checksumOk, CASES),
    },
  }
}
