/**
 * Vectors for the payment methods of an offer in src/lib/match: how a received list is read, and which
 * methods two offers share.
 */
import { PAY_METHODS, type PayMethod } from '../../src/contracts'
import { canonicalMethods, commonMethods } from '../../src/lib/match'
import { type CaseSpec, defineFunction, type VectorFile } from './kit'

const RECEIVED: Array<[string, unknown]> = [
  ['lightning only', ['lightning']],
  ['onchain only', ['onchain']],
  ['both in order', ['lightning', 'onchain']],
  ['both in reverse order', ['onchain', 'lightning']],
  ['lightning twice', ['lightning', 'lightning']],
  ['onchain twice', ['onchain', 'onchain']],
  ['both repeated and mixed up', ['onchain', 'lightning', 'onchain', 'lightning', 'onchain']],
  ['a long list of one method', Array<string>(100).fill('onchain')],
  ['empty list', []],
  ['capitalised Lightning', ['Lightning']],
  ['upper case LIGHTNING', ['LIGHTNING']],
  ['camel case onChain', ['onChain']],
  ['hyphenated on-chain', ['on-chain']],
  ['another word', ['cash']],
  ['empty text', ['']],
  ['leading space', [' lightning']],
  ['trailing newline', ['onchain\n']],
  ['two methods in one text', ['lightning,onchain']],
  ['the name of an object member', ['toString']],
  ['an unknown word after a known one', ['lightning', 'cash']],
  ['an unknown word before a known one', ['cash', 'onchain']],
  ['an unknown word beside both', ['lightning', 'onchain', 'cash']],
  ['a number in the list', [1]],
  ['null in the list', [null]],
  ['a boolean in the list', [true]],
  ['undefined in the list', [undefined]],
  ['a nested list', [['lightning']]],
  ['an object in the list', [{ method: 'lightning' }]],
  ['a number after a known method', ['lightning', 0]],
  ['null beside both', ['lightning', 'onchain', null]],
  ['a method as text, not a list', 'lightning'],
  ['empty text, not a list', ''],
  ['null, not a list', null],
  ['undefined, not a list', undefined],
  ['a number, not a list', 1],
  ['a boolean, not a list', true],
  ['an empty object, not a list', {}],
  ['an object keyed by method, not a list', { lightning: true }],
  ['an object shaped like a list', { 0: 'lightning', length: 1 }],
]

/** Every list a read offer can hold. */
const READ_LISTS: PayMethod[][] = [['lightning'], ['onchain'], [...PAY_METHODS]]

const label = (methods: PayMethod[]) => methods.join(' and ')

const PAIRS: CaseSpec[] = READ_LISTS.flatMap((a) => READ_LISTS.map((b): CaseSpec => [`methods: common ${label(a)} with ${label(b)}`, [a, b]]))

const REVERSED: PayMethod[] = ['onchain', 'lightning']

/** Lists no reader gives, which show that the order of the result does not come from the arguments. */
const UNORDERED: CaseSpec[] = [
  ['methods: common order with the first list reversed', [REVERSED, [...PAY_METHODS]], { outOfDomain: true }],
  ['methods: common order with the second list reversed', [[...PAY_METHODS], REVERSED], { outOfDomain: true }],
  ['methods: common order with both lists reversed', [REVERSED, REVERSED], { outOfDomain: true }],
]

export function vectorFile(): VectorFile {
  return {
    module: 'offer',
    constants: {},
    functions: {
      canonicalMethods: defineFunction(
        ['v'],
        canonicalMethods,
        RECEIVED.map(([n, v]): CaseSpec => [`methods: canonical ${n}`, [v]]),
      ),
      commonMethods: defineFunction(['a', 'b'], commonMethods, [...PAIRS, ...UNORDERED]),
    },
  }
}
