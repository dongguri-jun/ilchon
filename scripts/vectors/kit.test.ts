import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { setImmediate } from 'node:timers/promises'
import { fileURLToPath } from 'node:url'
import { randomBytes } from '@noble/hashes/utils.js'
import { defineFunction, withSeed } from './kit'

/** The first 64 bytes of the stream of "t", computed apart from this code. */
const FIXED = {
  name: 't',
  hex: '406a202b87a1b639417da4d2e5d2090b8e4d91be8a64ae09703d7d6a20f7a61252a52b481111ef298f3d54ecd4b0cba04acc745e8e543acb50df962a866c5abd',
}

const hex = (bytes: Uint8Array) => Buffer.from(bytes).toString('hex')
const take = (length: number) => hex(crypto.getRandomValues(new Uint8Array(length)))
const KIT = new URL('./kit.ts', import.meta.url)
const node = (args: string[], input?: string) => spawnSync(process.execPath, [...process.execArgv.filter((a) => a !== '--test'), ...args], { encoding: 'utf8', input })
const kit = (...args: string[]) => node([fileURLToPath(KIT), ...args])

test('getRandomValues hands out the fixed stream, continuing across calls of any size', () => {
  assert.equal(
    withSeed(FIXED.name, () => take(64)),
    FIXED.hex,
  )
  assert.equal(
    withSeed(FIXED.name, () => take(10) + take(0) + take(30) + take(24)),
    FIXED.hex,
  )
})

test('spec/vectors/seeded_entropy.json holds the fixed value, and the stream of its name gives it', () => {
  const file = JSON.parse(readFileSync(new URL('../../spec/vectors/seeded_entropy.json', import.meta.url), 'utf8')) as { name: string; hex: string }
  assert.equal(
    withSeed(file.name, () => take(file.hex.length / 2)),
    file.hex,
  )
  assert.equal(file.hex, FIXED.hex)
})

test('a view gets the bytes in place and nothing around it changes', () => {
  const buffer = new Uint8Array(16)
  const view = new Uint32Array(buffer.buffer, 4, 2)
  const returned = withSeed(FIXED.name, () => crypto.getRandomValues(view))
  assert.equal(returned, view)
  assert.equal(hex(buffer), `00000000${FIXED.hex.slice(0, 16)}00000000`)
})

test('code that asks through a library is seeded too', () => {
  assert.equal(
    withSeed(FIXED.name, () => hex(randomBytes(64))),
    FIXED.hex,
  )
})

test('a request the platform refuses is refused and uses no seeded bytes', () => {
  withSeed(FIXED.name, () => {
    assert.throws(() => crypto.getRandomValues(new Uint8Array(65_537)), { name: 'QuotaExceededError' })
    assert.throws(() => crypto.getRandomValues(new Float64Array(1) as unknown as Uint8Array<ArrayBuffer>), { name: 'TypeMismatchError' })
    assert.equal(take(64), FIXED.hex)
  })
})

const REAL = crypto.getRandomValues

function assertRestored() {
  assert.equal(crypto.getRandomValues, REAL)
  assert.notEqual(take(32), FIXED.hex.slice(0, 64))
}

test('the real function is back after a return and after a throw', () => {
  withSeed(FIXED.name, () => take(1))
  assertRestored()
  assert.throws(
    () =>
      withSeed(FIXED.name, () => {
        throw new RangeError('boom')
      }),
    RangeError,
  )
  assertRestored()
})

test('a seed inside a seed is refused, and the outer stream goes on', () => {
  withSeed(FIXED.name, () => {
    const first = take(10)
    assert.throws(() => withSeed('other', () => 0), /already running/)
    assert.equal(first + take(54), FIXED.hex)
  })
  assertRestored()
})

test('a function whose result has a then method is refused, after the real function is back', () => {
  const throwingThen = () => {
    throw new RangeError('then')
  }
  // biome-ignore lint/suspicious/noThenProperty: thenables that are not promises are what is refused here
  const results: Array<() => unknown> = [async () => 1, () => ({ then: () => {} }), () => Object.assign(() => 0, { then: () => {} }), () => ({ then: throwingThen })]
  for (const fn of results) {
    assert.throws(() => withSeed(FIXED.name, fn), /synchronous/)
    assertRestored()
  }
  assert.equal(
    withSeed(FIXED.name, () => take(64)),
    FIXED.hex,
  )
})

test('the real function is back before the result is asked for then', () => {
  let seen: unknown
  const result = {
    // biome-ignore lint/suspicious/noThenProperty: reading then is what is observed here
    get then() {
      seen = crypto.getRandomValues
      return undefined
    },
  }
  assert.equal(
    withSeed(FIXED.name, () => result),
    result,
  )
  assert.equal(seen, REAL)
})

test('the rejection of a refused async function is not left unhandled', async () => {
  assert.throws(
    () =>
      withSeed(FIXED.name, async () => {
        throw new RangeError('boom')
      }),
    /synchronous/,
  )
  assertRestored()
  // An unhandled rejection is reported only after the microtasks have run; stay in the test until then.
  await setImmediate()
})

test('a script read from standard input can import withSeed', () => {
  const script = `
    import { withSeed } from ${JSON.stringify(KIT.href)}
    console.log(withSeed('${FIXED.name}', () => Buffer.from(crypto.getRandomValues(new Uint8Array(64))).toString('hex')))
  `
  const ran = node(['-'], script)
  assert.equal(ran.status, 0, ran.stderr)
  assert.equal(ran.stdout, `${FIXED.hex}\n`)
})

test('--dump prints the first bytes of the stream as one line of hex', () => {
  const ran = kit('--dump', 'abc', '40')
  const block = (i: number) =>
    createHash('sha256')
      .update(`abc\0\0\0${String.fromCharCode(i)}`)
      .digest('hex')
  assert.equal(ran.status, 0, ran.stderr)
  assert.equal(ran.stdout, `${(block(0) + block(1)).slice(0, 80)}\n`)
})

test('--dump without a whole byte count fails with one line', () => {
  const ran = kit('--dump', 'abc', '-1')
  assert.equal(ran.status, 64)
  assert.match(ran.stderr, /^ERROR [^\n]*\n$/)
})

test('an override replaces the result of its case and marks it corrected', () => {
  const half = (n: number) => {
    if (n < 0) throw new RangeError('negative')
    return n / 2
  }
  const { cases } = defineFunction(
    ['n'],
    half,
    [
      ['even', [4]],
      ['odd', [3]],
      ['negative', [-1]],
    ],
    {
      expectedOverride: {
        odd: { corrected: '1', error: 'TypeError' },
        negative: { corrected: '2', expected: undefined },
      },
    },
  )
  assert.deepEqual(cases, [
    { name: 'even', input: { n: 4 }, expected: 2 },
    { name: 'odd', input: { n: 3 }, error: 'TypeError', corrected: '1' },
    { name: 'negative', input: { n: -1 }, expected: { $: 'undefined' }, corrected: '2' },
  ])
})

test('an override that names no case is an error', () => {
  assert.throws(() => defineFunction(['n'], (n: number) => n, [['one', [1]]], { expectedOverride: { two: { corrected: '1', expected: 2 } } }), /missing case: two/)
})
