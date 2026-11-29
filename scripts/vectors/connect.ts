/**
 * Vectors for connecting two people: the text of a connect QR (src/lib/connect) and how long a scan of a
 * contact lives (src/engine). A name starts with `ok:` or `reject:` for a text that is read or refused
 * (and `ok:` for a written one), and with `ttl:` for a lifetime in milliseconds.
 */
import type { ConnectPayload } from '../../src/contracts'
import { HOLDER_PAIR_MS, holderScanTtl } from '../../src/engine/index'
import { decodePayload, encodePayload } from '../../src/lib/connect'
import { type CaseSpec, defineFunction, EDGE_CHARS, type VectorFile } from './kit'

const PREFIX = 'ilchon:'
const BODY_MAX = 1024

const PK = '0123456789abcdef'.repeat(4)
const CODE = 'fedcba9876543210'.repeat(2)
const KP = 'a1b2c3d4e5f60718'.repeat(4)
const EXP = 1_800_000_000_000

const PAYLOAD: ConnectPayload = { v: 2, pk: PK, code: CODE, exp: EXP, kp: KP }
const FIELDS: Record<string, unknown> = { ...PAYLOAD }

/** A QR text whose body is these bytes, one per character of `bytes` (U+0000 to U+00FF). */
const carrying = (bytes: string) => PREFIX + Buffer.from(bytes, 'latin1').toString('base64url')
const carryingJson = (value: unknown) => carrying(JSON.stringify(value))
const withFields = (changes: Record<string, unknown>) => carryingJson({ ...FIELDS, ...changes })
const without = (field: string) => carryingJson(Object.fromEntries(Object.entries(FIELDS).filter(([k]) => k !== field)))
/** The valid JSON with the value of `exp` written as `literal`, which need not be JSON. */
const withExpWritten = (literal: string) => carrying(JSON.stringify(FIELDS).replace(`"exp":${EXP}`, `"exp":${literal}`))
/** A valid QR text, but for an extra field that brings its body to `chars` characters. */
function bodyOfLength(chars: number): string {
  const bytes = Math.floor((chars * 3) / 4)
  const bare = JSON.stringify({ ...FIELDS, x: '' }).length
  const text = withFields({ x: 'x'.repeat(bytes - bare) })
  if (text.length !== PREFIX.length + chars) throw new Error(`no body of ${chars} characters`)
  return text
}

const VALID = encodePayload(PAYLOAD)
const BODY = VALID.slice(PREFIX.length)
const URL_SAFE = withFields({ x: '???>>>' })
if (!URL_SAFE.slice(PREFIX.length).includes('-') || !URL_SAFE.includes('_')) throw new Error('the URL-safe case lacks - or _')

/** Sets the lowest bit of the last body character, which must be one of its unused bits. */
function withUnusedBitSet(text: string): string {
  if ((text.length - PREFIX.length) % 4 === 0) throw new Error('no unused bits to set')
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_'
  return text.slice(0, -1) + alphabet[alphabet.indexOf(text.slice(-1)) | 1]
}

/** The edge characters `trim()` removes; the others stay and spoil the text. */
const TRIMMED = new Set([
  'tab',
  'line feed',
  'vertical tab',
  'form feed',
  'carriage return',
  'space',
  'U+00A0 no-break space',
  'U+1680 ogham space',
  'U+2000 en quad',
  'U+2028 line separator',
  'U+2029 paragraph separator',
  'U+202F narrow no-break space',
  'U+205F medium mathematical space',
  'U+3000 ideographic space',
  'U+FEFF byte order mark',
])

const EDGES = EDGE_CHARS.map(([label, ch]): CaseSpec => [`${TRIMMED.has(label) ? 'ok' : 'reject'}: ${label} around the text`, [`${ch}${VALID}${ch}`]])

/** The ways a hex field of `length` characters can be wrong, and the one way it is right. */
function hexFieldCases(field: 'pk' | 'code' | 'kp'): CaseSpec[] {
  const good = PAYLOAD[field]
  const wrong: Array<[string, unknown]> = [
    ['upper case', good.toUpperCase()],
    ['one upper case letter', good.replace('a', 'A')],
    ['one character short', good.slice(1)],
    ['one character long', `${good}0`],
    ['empty', ''],
    ['a letter past f', `g${good.slice(1)}`],
    ['a full-width digit', `０${good.slice(1)}`],
    ['a leading space', ` ${good.slice(1)}`],
    ['a newline after it', `${good}\n`],
    ['a number', 1],
    ['null', null],
    ['a list holding the right text', [good]],
  ]
  return [
    [`reject: ${field} missing`, [without(field)]],
    ...wrong.map(([label, value]): CaseSpec => [`reject: ${field} ${label}`, [withFields({ [field]: value })]]),
    [`ok: ${field} of zeros`, [withFields({ [field]: '0'.repeat(good.length) })]],
  ]
}

const DECODE_CASES: CaseSpec[] = [
  ['reject: not a string, a number', [2], { outOfDomain: true }],
  ['reject: not a string, null', [null], { outOfDomain: true }],
  ['reject: not a string, undefined', [undefined], { outOfDomain: true }],
  ['reject: not a string, an object', [FIELDS], { outOfDomain: true }],

  ['reject: empty text', ['']],
  ['reject: only whitespace', [' \n\t ']],
  ['reject: no prefix', [BODY]],
  ['reject: another prefix', [`nostr:${BODY}`]],
  ['reject: prefix in upper case', [`ILCHON:${BODY}`]],
  ['reject: prefix without the colon', [`ilchon${BODY}`]],
  ['reject: text before the prefix', [`see ${VALID}`]],
  ['reject: prefix twice', [`${PREFIX}${VALID}`]],

  ['reject: empty body', [PREFIX]],
  ['reject: empty body with spaces after the prefix', [`${PREFIX}   `]],
  ['reject: body of 1025 characters', [`${bodyOfLength(BODY_MAX)}A`]],
  ['reject: body of 1026 characters that would otherwise be read', [bodyOfLength(BODY_MAX + 2)]],

  ['reject: space after the prefix', [`${PREFIX} ${BODY}`]],
  ['reject: line break inside the body', [`${PREFIX}${BODY.slice(0, 20)}\n${BODY.slice(20)}`]],
  ['reject: padding character', [`${VALID}=`]],
  ['reject: plus sign in the body', [URL_SAFE.replaceAll('-', '+')]],
  ['reject: slash in the body', [URL_SAFE.replaceAll('_', '/')]],
  ['reject: full stop after the body', [`${VALID}.`]],
  ['reject: non-ASCII letter in the body', [`${PREFIX}é${BODY.slice(1)}`]],

  ['reject: a body length no base64 has', [`${PREFIX}AAAAA`]],
  ['reject: one body character', [`${PREFIX}e`]],
  ['reject: body cut short', [VALID.slice(0, -8)]],
  ['reject: body that is not JSON', [carrying('hello')]],
  ['reject: JSON with a trailing comma', [carrying(`${JSON.stringify(FIELDS).slice(0, -1)},}`)]],
  ['reject: JSON followed by more', [carrying(`${JSON.stringify(FIELDS)}x`)]],
  ['reject: JSON after a UTF-8 byte order mark', [carrying(`ï»¿${JSON.stringify(FIELDS)}`)]],
  ['reject: a raw control character inside a JSON string', [carrying(JSON.stringify({ ...FIELDS, x: '|' }).replace('|', '\u0001'))]],

  ['reject: JSON that is a list', [carryingJson([FIELDS])]],
  ['reject: JSON that is an empty list', [carryingJson([])]],
  ['reject: JSON that is null', [carryingJson(null)]],
  ['reject: JSON that is a number', [carryingJson(2)]],
  ['reject: JSON that is a string', [carryingJson(JSON.stringify(FIELDS))]],
  ['reject: JSON that is true', [carryingJson(true)]],
  ['reject: JSON that is an empty object', [carryingJson({})]],

  ['reject: v missing', [without('v')]],
  ['reject: v 1', [withFields({ v: 1 })]],
  ['reject: v 3', [withFields({ v: 3 })]],
  ['reject: v as text', [withFields({ v: '2' })]],
  ['reject: v null', [withFields({ v: null })]],
  ['reject: a version 1 payload without kp', [carryingJson({ v: 1, pk: PK, code: CODE, exp: EXP })]],

  ...hexFieldCases('pk'),
  ...hexFieldCases('code'),
  ...hexFieldCases('kp'),

  ['reject: exp missing', [without('exp')]],
  ['reject: exp written NaN', [withExpWritten('NaN')]],
  ['reject: exp written Infinity', [withExpWritten('Infinity')]],
  ['reject: exp too large to be finite', [withExpWritten('1e400')]],
  ['reject: exp too small to be finite', [withExpWritten('-1e400')]],
  ['reject: exp as text', [withFields({ exp: String(EXP) })]],
  ['reject: exp null', [withFields({ exp: null })]],
  ['reject: exp true', [withFields({ exp: true })]],
  ['reject: exp in a list', [withFields({ exp: [EXP] })]],

  ['ok: a written payload', [VALID]],
  ...EDGES,
  ['ok: several kinds of whitespace on both sides', [` \r\n\t${VALID}　\n `]],
  ['ok: keys in another order', [carryingJson({ kp: KP, exp: EXP, code: CODE, pk: PK, v: 2 })]],
  ['ok: spaces and line breaks inside the JSON', [carrying(JSON.stringify(FIELDS, null, 2))]],
  ['ok: an extra field is dropped', [withFields({ name: 'x' })]],
  ['ok: a key twice, the last one counts', [carrying(`{"v":1,${JSON.stringify(FIELDS).slice(1)}`)]],
  ['reject: a key twice, the last one is wrong', [carrying(`${JSON.stringify(FIELDS).slice(0, -1)},"v":1}`)]],
  ['ok: v written 2.0', [carrying(JSON.stringify(FIELDS).replace('"v":2', '"v":2.0'))]],
  ['ok: an escaped character in pk', [carrying(JSON.stringify(FIELDS).replace('"pk":"0', '"pk":"\\u0030'))]],
  ['ok: exp zero', [withFields({ exp: 0 })]],
  ['ok: exp negative', [withFields({ exp: -1 })]],
  ['ok: exp with a fraction', [withFields({ exp: 1.5 })]],
  ['ok: exp written with an exponent', [withExpWritten('1.8e12')]],
  ['ok: exp past the safe integers', [withExpWritten('1e300')]],
  ['ok: a body with - and _', [URL_SAFE]],
  ['ok: unused bits of the last character set', [withUnusedBitSet(withFields({ x: '' }))]],
  ['ok: an extra field with bytes that are not UTF-8', [carrying(JSON.stringify({ ...FIELDS, x: 'ÿ\u0080' }))]],
  ['ok: body of exactly 1024 characters', [bodyOfLength(BODY_MAX)]],
  ['ok: body of 1024 characters with whitespace around it', [`  ${bodyOfLength(BODY_MAX)}\n`]],
]

const ENCODE_CASES: CaseSpec[] = [
  ['ok: write a payload', [PAYLOAD]],
  ['ok: write keys given in another order', [{ kp: KP, exp: EXP, code: CODE, pk: PK, v: 2 }]],
  ['ok: write without an extra field', [{ ...PAYLOAD, name: 'x' }]],
  ['ok: write exp zero', [{ ...PAYLOAD, exp: 0 }]],
  ['ok: write exp negative', [{ ...PAYLOAD, exp: -1 }]],
  ['ok: write exp with a fraction', [{ ...PAYLOAD, exp: 1.5 }]],
  ['ok: write the largest safe exp', [{ ...PAYLOAD, exp: Number.MAX_SAFE_INTEGER }]],
  ['ok: write a body that needs no padding', [{ ...PAYLOAD, exp: 1 }]],
  ['ok: write a body one byte short of a group', [{ ...PAYLOAD, exp: 12 }]],
  ['ok: write a body two bytes short of a group', [{ ...PAYLOAD, exp: 123 }]],
]

const TTL_CASES: CaseSpec[] = [
  ['ttl: no pairing window', [0]],
  ['ttl: one millisecond', [1]],
  ['ttl: half a minute', [30_000]],
  ['ttl: one minute', [60_000]],
  ['ttl: the default window of 5 minutes', [HOLDER_PAIR_MS]],
  ['ttl: one hour', [3_600_000]],
]

/** Fails the export when what a decode case is named does not match whether its text is read. */
function checkedDecodeCases(): CaseSpec[] {
  for (const [name, [text]] of DECODE_CASES) {
    const prefix = decodePayload(text as string) === null ? 'reject:' : 'ok:'
    if (!name.startsWith(prefix)) throw new Error(`decodePayload gives "${prefix}" for the case ${name}`)
  }
  return DECODE_CASES
}

export function vectorFile(): VectorFile {
  return {
    module: 'connect',
    constants: { HOLDER_PAIR_MS },
    functions: {
      encodePayload: defineFunction(['p'], encodePayload, ENCODE_CASES),
      decodePayload: defineFunction(['text'], decodePayload, checkedDecodeCases()),
      holderScanTtl: defineFunction(['pairMs'], holderScanTtl, TTL_CASES),
    },
  }
}
