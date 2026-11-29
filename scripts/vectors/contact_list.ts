/**
 * Vectors for the plaintext of the encrypted contact list (src/engine/contact-list): how it is written and
 * read, its digest, and the merge of one copy into my list. The cases are named after the checks of
 * scripts/check-list.ts that use their inputs; sealing and encryption are not part of them.
 *
 * The lists and the plan that encodeList, digest, mergeInto and applyPlanTo take are passed as JSON text,
 * which holds their entries as the arrays they are: parse it, then call the function.
 *
 * encodeList: a case with `error` is a list too big to write, where it threw Error('list-too-big').
 * decodeList: `expected` is null for a copy that is dropped whole.
 */
import {
  applyPlanTo,
  decodeList,
  digest,
  EMPTY_DIGEST,
  encodeList,
  LIST_BYTES,
  LIST_ENTRIES_MAX,
  LIST_FUTURE_MS,
  type ListBody,
  type ListView,
  type MergePlan,
  mergeInto,
} from '../../src/engine/contact-list'
import { NAME_MAX } from '../../src/engine/util'
import { type CaseSpec, defineFunction, type FunctionVectors, type VectorFile } from './kit'

// The ilchon key of the NIP-06 test words (account 4242).
const MY_PK = 'd13ce3936b2f4925c59422feaff22eda09467fe1fe706699bb443f2c893a22fb'
const NOW = Date.UTC(2026, 10, 13, 12, 0, 0)
const KO40 = '가'.repeat(20) + '나'.repeat(20)

const hex = (n: number) => n.toString(16).padStart(64, '0')
const bytes = (s: string) => new TextEncoder().encode(s).length
const view = (c: ListView['c'], d: ListView['d']): ListView => ({ c, d })
const body = (c: ListView['c'], d: ListView['d']): ListBody => ({ v: 1, c, d })

/** n contacts with 40-character Korean names (120 UTF-8 bytes each). */
function koreanContacts(n: number, from = 1): ListView['c'] {
  return Array.from({ length: n }, (_, i): ListView['c'][number] => [hex(from + i), KO40, NOW - 1000 - i])
}

/** Any value of an object padded the way encodeList pads, so decodeList sees the right size. */
function padded(obj: Record<string, unknown>): string {
  const head = JSON.stringify({ ...obj, p: '' })
  return `${head.slice(0, -2)}${' '.repeat(Math.max(0, LIST_BYTES - bytes(head)))}"}`
}

/** A JSON text followed by white space up to the list size: valid JSON that is not a list object. */
const spaced = (json: string) => json + ' '.repeat(LIST_BYTES - bytes(json))

/** A list whose encoding with an empty pad takes exactly `size` bytes. */
function listOfSize(size: number): ListBody {
  const contacts = koreanContacts(150)
  const bare = (name: string) => body([...contacts, [hex(900), name, NOW]], [])
  const left = () => size - bytes(JSON.stringify({ ...bare(''), p: '' }))
  while (left() > NAME_MAX) contacts.push([hex(contacts.length + 1), '', NOW])
  while (left() < 0) contacts.pop()
  const list = bare('x'.repeat(left()))
  if (bytes(JSON.stringify({ ...list, p: '' })) !== size) throw new Error(`no list of ${size} bytes`)
  return list
}

/** The vectors of a function whose arguments are passed as JSON text. */
function overJsonText<A extends unknown[]>(argNames: string[], fn: (...args: A) => unknown, specs: Array<[name: string, args: A]>): FunctionVectors {
  return defineFunction(
    argNames,
    (...texts: string[]) => fn(...(texts.map((text) => JSON.parse(text)) as A)),
    specs.map(([name, args]): CaseSpec => [name, args.map((arg) => JSON.stringify(arg))]),
  )
}

const EMPTY = body([], [])
const ONE = body([[hex(7), 'Mina', NOW - 5000]], [])
const MANY = body(koreanContacts(150), [])
const SIZES: Array<[string, ListBody]> = [
  ['0 contacts', EMPTY],
  ['1 contact', ONE],
  ['150 contacts with 40 Korean characters', MANY],
]

const UNORDERED = view(
  [
    [hex(2), 'b', 2],
    [hex(1), 'a', 1],
  ],
  [
    [hex(4), 9],
    [hex(3), 8],
  ],
)
const ORDERED = view([...UNORDERED.c].reverse(), [...UNORDERED.d].reverse())

const ENCODE: Array<[string, [ListBody]]> = [
  ...SIZES.map(([what, list]): [string, [ListBody]] => [`L-2: ${what}`, [list]]),
  [
    'L-2: entries are sorted by pubkey',
    [
      body(
        [
          [hex(9), 'b', 1],
          [hex(3), 'a', 2],
        ],
        [
          [hex(8), 3],
          [hex(2), 4],
        ],
      ),
    ],
  ],
  ['L-3: a list that fills every byte, with an empty pad', [listOfSize(LIST_BYTES)]],
  ['L-3: a list one byte too big', [listOfSize(LIST_BYTES + 1)]],
  ['L-3: 170 contacts with 40 Korean characters', [body(koreanContacts(170), [])]],
  [
    'L-3: 100 nameless contacts and 300 deletions',
    [
      body(
        koreanContacts(100).map(([pk, , at]): ListView['c'][number] => [pk, '', at]),
        Array.from({ length: 300 }, (_, i): ListView['d'][number] => [hex(5000 + i), NOW - i]),
      ),
    ],
  ],
  ...SIZES.map(([what, list]): [string, [ListBody]] => [`L-4: the plaintext of ${what}`, [list]]),
  [
    'L-4: the plaintext with names and a deletion',
    [
      body(
        [
          [hex(11), 'Mina-secret-name', NOW - 10],
          [hex(12), '민아비밀이름', NOW - 9],
        ],
        [[hex(13), NOW - 8]],
      ),
    ],
  ],
  ['L-6: unordered entries', [body(UNORDERED.c, UNORDERED.d)]],
]

/** Fails the export when encodeList throws for another reason than the size: a case records only the class thrown. */
function assertOnlyTooBigThrows(): void {
  for (const [what, [list]] of ENCODE) {
    try {
      encodeList(list)
    } catch (e) {
      if (!(e instanceof Error) || e.message !== 'list-too-big') throw new Error(`${what}: threw ${String(e)}`)
    }
  }
}

const GOOD = { v: 1, c: [[hex(21), 'Kim', NOW - 1]], d: [[hex(22), NOW - 2]] }
const withContact = (...entry: unknown[]) => padded({ ...GOOD, c: [entry] })
const withDeletion = (...entry: unknown[]) => padded({ ...GOOD, d: [entry] })
const tooMany = Array.from({ length: LIST_ENTRIES_MAX + 1 }, () => 0)

const REJECTED: Array<[string, string]> = [
  ['v: 2 (unknown version)', padded({ ...GOOD, v: 2 })],
  ['no v', padded({ c: GOOD.c, d: GOOD.d })],
  ['no c', padded({ v: 1, d: GOOD.d })],
  ['d not an array', padded({ v: 1, c: GOOD.c, d: {} })],
  ['upper-case pubkey', withContact(hex(21).replace(/0/g, 'A').toUpperCase(), 'Kim', 1)],
  ['short pubkey', withContact('ab', 'Kim', 1)],
  ['my own pubkey in c', withContact(MY_PK, 'me', 1)],
  ['my own pubkey in d', withDeletion(MY_PK, 1)],
  ['41-character name', withContact(hex(21), 'x'.repeat(41), 1)],
  ['name not a string', withContact(hex(21), 5, 1)],
  ['negative createdAt', withContact(hex(21), 'Kim', -1)],
  ['negative deletion time', withDeletion(hex(22), -5)],
  ['time not finite (string)', withDeletion(hex(22), 'soon')],
  ['entry of the wrong length', withContact(hex(21), 'Kim')],
  ['createdAt 1 ms more than 10 minutes in the future', withContact(hex(21), 'Kim', NOW + LIST_FUTURE_MS + 1)],
  ['deletion 1 ms more than 10 minutes in the future', withDeletion(hex(22), NOW + LIST_FUTURE_MS + 1)],
  ['pad that is not spaces', padded(GOOD).replace(/ {3}"}$/, 'xyz"}')],
  ['broken JSON, two bytes short', `{${padded(GOOD).slice(1, -2)}`],
  ['no closing brace, at the exact size', padded(GOOD).replace(/}$/, ' ')],
  ['truncated (one byte short)', padded(GOOD).slice(0, -1)],
  ['one byte too long', `${padded(GOOD)} `],
  ['short but valid JSON (not padded)', JSON.stringify(GOOD)],
  [
    'braces replaced by brackets',
    padded(EMPTY as unknown as Record<string, unknown>)
      .replace(/^\{/, '[')
      .replace(/\}$/, ']'),
  ],
  ['JSON null', spaced('null')],
  ['a JSON array', spaced('[1]')],
  ['a JSON number', spaced('1')],
  ['no pad', spaced(JSON.stringify(GOOD))],
  [`${LIST_ENTRIES_MAX + 1} items in c`, padded({ ...GOOD, c: tooMany })],
  [`${LIST_ENTRIES_MAX + 1} items in d`, padded({ ...GOOD, d: tooMany })],
  ['contact entry not an array', padded({ ...GOOD, c: [hex(21)] })],
  ['deletion entry not an array', padded({ ...GOOD, d: [hex(22)] })],
  ['deletion entry of the wrong length', withDeletion(hex(22), 1, 2)],
  ['pubkey not a string', withContact(21, 'Kim', 1)],
  // 1e999 is valid JSON that reads as Infinity, which JSON.stringify cannot write.
  ['time too large for a number', withDeletion(hex(22), 'huge').replace('"huge"]', '1e999] ')],
  ['21 emoji: 42 UTF-16 code units', withContact(hex(21), '😀'.repeat(21), 1)],
]

const READ: Array<[string, string]> = [
  ['a well-formed copy', padded(GOOD)],
  ['createdAt exactly 10 minutes in the future', withContact(hex(21), 'Kim', NOW + LIST_FUTURE_MS)],
  ['deletion exactly 10 minutes in the future', withDeletion(hex(22), NOW + LIST_FUTURE_MS)],
  ['a 40-character name, trimmed', withContact(hex(21), `  ${'y'.repeat(40)}  `, 1)],
  ['20 emoji: 40 UTF-16 code units', withContact(hex(21), '😀'.repeat(20), 1)],
  ['U+00A0 and U+FEFF are trimmed off a name', withContact(hex(21), '\u00a0\ufeffKim\ufeff\u00a0', 1)],
  ['U+0085 and U+200B stay in a name', withContact(hex(21), '\u0085\u200bKim\u200b\u0085', 1)],
  ['a time with a fraction', withContact(hex(21), 'Kim', 1.5)],
  [
    'a pubkey twice in c keeps the first',
    padded({
      v: 1,
      c: [
        [hex(31), 'first', 1],
        [hex(31), 'second', 2],
      ],
      d: [],
    }),
  ],
  [
    'a pubkey twice in d keeps the first',
    padded({
      v: 1,
      c: [],
      d: [
        [hex(31), 1],
        [hex(31), 2],
      ],
    }),
  ],
  [
    'a pubkey in c and d keeps the later one, the deletion on a tie',
    padded({
      v: 1,
      c: [
        [hex(41), 'a', 100],
        [hex(42), 'b', 300],
      ],
      d: [
        [hex(41), 100],
        [hex(42), 200],
      ],
    }),
  ],
]

const decodeCase = (name: string, payload: unknown, options = {}): CaseSpec => [name, [payload, MY_PK, NOW], options]

const DECODE: CaseSpec[] = [
  ...SIZES.map(([what, list]) => decodeCase(`L-2: ${what}`, encodeList(list))),
  ...READ.map(([what, payload]) => decodeCase(`L-5: read: ${what}`, payload)),
  ...REJECTED.map(([what, payload]) => decodeCase(`L-5: rejected: ${what}`, payload)),
  decodeCase('L-5: rejected: not a string', 5, { outOfDomain: true }),
  decodeCase('L-6: the encoding of unordered entries', encodeList(body(UNORDERED.c, UNORDERED.d))),
]

/** Fails the export when a copy meant to be read is dropped, or the other way round. */
function assertReadAndRejected(): void {
  for (const [what, payload] of READ) if (decodeList(payload, MY_PK, NOW) === null) throw new Error(`dropped: ${what}`)
  for (const [what, payload] of REJECTED) if (decodeList(payload, MY_PK, NOW) !== null) throw new Error(`read: ${what}`)
}

type DigestSpec = [string, [ListView['c'], ListView['d']]]

const digestCase = (name: string, list: ListView): DigestSpec => [name, [list.c, list.d]]

const DIGEST: DigestSpec[] = [
  digestCase('L-6: an empty list', view([], [])),
  digestCase('L-6: unordered entries', UNORDERED),
  digestCase('L-6: the same entries in order', ORDERED),
  digestCase('L-6: the entries read back from their padded encoding', decodeList(encodeList(body(UNORDERED.c, UNORDERED.d)), MY_PK, NOW)!),
  digestCase(
    'L-6: one name differs',
    view(
      [
        [hex(1), 'a', 1],
        [hex(2), 'B', 2],
      ],
      ORDERED.d,
    ),
  ),
  digestCase('L-6: names that JSON escapes or keeps', view([[hex(1), '"\\/\b\f\n\r\t\u0000\u001f\u007f\u2028\u2029 민 😀 \ud800', 1.5]], [])),
]

type Merge = [name: string, local: ListView, copy: ListView]

const X = hex(50)
const BIG = view(
  [
    [hex(1), 'a', 1],
    [hex(2), 'b', 2],
  ],
  [[hex(3), 3]],
)

const ROWS: Merge[] = [
  ['L-7: contact and contact: mine is kept', view([[X, 'mine', 10]], []), view([[X, 'theirs', 20]], [])],
  ['L-7: contact and a later deletion: removed', view([[X, 'n', 10]], []), view([], [[X, 20]])],
  ['L-7: contact and an earlier deletion: kept', view([[X, 'n', 30]], []), view([], [[X, 20]])],
  ['L-7: contact and a deletion at the same time: removed', view([[X, 'n', 20]], []), view([], [[X, 20]])],
  ['L-7: deletion and a later contact: revived', view([], [[X, 10]]), view([[X, 'back', 20]], [])],
  ['L-7: deletion and a contact at the same time: stays deleted', view([], [[X, 20]]), view([[X, 'old', 20]], [])],
  ['L-7: deletion and a later deletion: the later time', view([], [[X, 10]]), view([], [[X, 20]])],
  ['L-7: deletion and an earlier deletion: unchanged', view([], [[X, 20]]), view([], [[X, 10]])],
  ['L-7: nothing and a contact: added', view([], []), view([[X, 'new', 5]], [])],
  ['L-7: nothing and a deletion: a new deletion', view([], []), view([], [[X, 5]])],
  ['L-7: only mine: kept', view([[X, 'n', 1]], [[hex(51), 2]]), view([], [])],
]
const SELF: Merge = ['L-8: a list into itself', BIG, BIG]
const RESTORE: Merge = ['L-9: into an empty list', view([], []), BIG]

// Two devices from one start: a adds E, b adds G and deletes X. Each then merges the other.
const E = hex(60)
const G = hex(61)
const GONE = hex(62)
const B0 = hex(63)
const START = view(
  [
    [B0, 'b', 1],
    [GONE, 'x', 1],
  ],
  [],
)
const A_COPY = view([...START.c, [E, 'e', 5]], [])
const B_PLAN: MergePlan = { add: [{ pk: G, name: 'g', createdAt: 6 }], revive: [], remove: [{ pk: GONE, at: 7 }], tombs: [] }
const A = applyPlanTo(START, mergeInto(START, A_COPY))
const B = applyPlanTo(START, B_PLAN)
const CROSSING: Merge[] = [
  ['L-10: device a takes its new contact', START, A_COPY],
  ['L-10: device a merges device b', A, B],
  ['L-10: device b merges device a', B, A],
]

const RELINKED = view([[X, 'again', 300]], [])
const OLD_CONTACT = view([[X, 'old', 100]], [])
const OLD_DELETION = view([], [[X, 200]])
const OLD_COPIES: Merge[] = [
  ['L-11: an old contact into a contact linked again', RELINKED, OLD_CONTACT],
  ['L-11: an old deletion into a contact linked again', applyPlanTo(RELINKED, mergeInto(RELINKED, OLD_CONTACT)), OLD_DELETION],
  ['L-11: an old contact into a deletion', OLD_DELETION, OLD_CONTACT],
]

const MERGES: Merge[] = [...ROWS, SELF, RESTORE, ...CROSSING, ...OLD_COPIES]

type ApplySpec = [string, [ListView, MergePlan]]

const APPLY: ApplySpec[] = [
  ...[...ROWS, RESTORE].map(([name, local, copy]): ApplySpec => [name, [local, mergeInto(local, copy)]]),
  ['L-7: a planned deletion earlier than mine keeps the later time', [view([], [[X, 20]]), { add: [], revive: [], remove: [], tombs: [{ pk: X, at: 10 }] }]],
  ['L-10: device a takes its new contact', [START, mergeInto(START, A_COPY)]],
  ['L-10: device b adds one contact and deletes another', [START, B_PLAN]],
  ['L-10: device a merges device b', [A, mergeInto(A, B)]],
  ['L-10: device b merges device a', [B, mergeInto(B, A)]],
  ...OLD_COPIES.map(([name, local, copy]): ApplySpec => [name, [local, mergeInto(local, copy)]]),
]

export function vectorFile(): VectorFile {
  assertOnlyTooBigThrows()
  assertReadAndRejected()
  return {
    module: 'contact_list',
    constants: { LIST_BYTES, LIST_ENTRIES_MAX, LIST_FUTURE_MS, NAME_MAX, EMPTY_DIGEST },
    functions: {
      encodeList: overJsonText(['body'], encodeList, ENCODE),
      decodeList: defineFunction(['payload', 'myPubkey', 'nowMs'], decodeList, DECODE),
      digest: overJsonText(['c', 'd'], digest, DIGEST),
      mergeInto: overJsonText(
        ['local', 'copy'],
        mergeInto,
        MERGES.map(([name, local, copy]): [string, [ListView, ListView]] => [name, [local, copy]]),
      ),
      applyPlanTo: overJsonText(['local', 'plan'], applyPlanTo, APPLY),
    },
  }
}
