/**
 * Shared pieces of the reference vector export (scripts/export-vectors.ts).
 *
 *   tsx scripts/vectors/kit.ts --dump <name> <n>   the first n seeded bytes of <name> as one line of hex
 *
 * A vector file lists, per function, the input of each case and what the real implementation in src/
 * returned or threw. Values JSON cannot carry are written as one-key tagged objects:
 *   {"$":"NaN"} {"$":"Infinity"} {"$":"-Infinity"} {"$":"-0"} {"$":"undefined"}
 *   {"$":"int","value":"<decimal>"}      a whole number outside the safe integer range, exact
 *   {"$":"bigint","value":"<decimal>"}   a BigInt
 * Every other number is a plain JSON number, and a plain integer is always a safe integer.
 */
import { createHash } from 'node:crypto'
import { readdirSync, realpathSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

export type Json = null | boolean | number | string | Json[] | { [key: string]: Json }

export function encode(v: unknown): Json {
  if (v === undefined) return { $: 'undefined' }
  if (v === null || typeof v === 'boolean' || typeof v === 'string') return v
  if (typeof v === 'bigint') return { $: 'bigint', value: v.toString() }
  if (typeof v === 'number') {
    if (Number.isNaN(v)) return { $: 'NaN' }
    if (v === Infinity) return { $: 'Infinity' }
    if (v === -Infinity) return { $: '-Infinity' }
    if (Object.is(v, -0)) return { $: '-0' }
    if (Number.isInteger(v) && !Number.isSafeInteger(v)) return { $: 'int', value: BigInt(v).toString() }
    return v
  }
  if (Array.isArray(v)) return v.map(encode)
  if (typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, encode(x)]))
  throw new Error(`cannot encode ${typeof v}`)
}

export interface Case {
  name: string
  input: Record<string, Json>
  /** What the function returned. Absent when it threw. */
  expected?: Json
  /** The class name of what it threw. */
  error?: string
  /**
   * The input is outside what the callers pass (not an integer where whole amounts are
   * meant, a non-string where text is meant). The result is still what src/ does today.
   */
  outOfDomain?: true
  /**
   * The number of the correction that replaced the result: `expected` or `error` is what the rules
   * require, not what src/ does today.
   */
  corrected?: string
}

export interface FunctionVectors {
  args: string[]
  cases: Case[]
}

export interface VectorFile {
  module: string
  constants: Record<string, Json>
  functions: Record<string, FunctionVectors>
}

export interface CaseOptions {
  outOfDomain?: boolean
}

/** One case: a name, the arguments in call order (fewer than `args` means the rest were not passed), options. */
export type CaseSpec = [name: string, args: unknown[]] | [name: string, args: unknown[], options: CaseOptions]

/** The result a corrected case must have instead of what src/ gives, with the number of the correction. */
export type ExpectedOverride = { corrected: string } & ({ expected: unknown } | { error: string })

export interface FunctionOptions {
  /** Corrected results by case name. Every name must be a case of the function. */
  expectedOverride?: Record<string, ExpectedOverride>
}

export function defineFunction(argNames: string[], impl: (...args: never[]) => unknown, specs: CaseSpec[], functionOptions: FunctionOptions = {}): FunctionVectors {
  const overrides = new Map(Object.entries(functionOptions.expectedOverride ?? {}))
  const seen = new Set<string>()
  const cases = specs.map(([name, args, options]) => {
    if (seen.has(name)) throw new Error(`duplicate case name: ${name}`)
    seen.add(name)
    if (args.length > argNames.length) throw new Error(`too many arguments: ${name}`)
    const input: Record<string, Json> = {}
    args.forEach((a, i) => {
      input[argNames[i]] = encode(a)
    })
    const c: Case = { name, input }
    try {
      c.expected = encode((impl as (...a: unknown[]) => unknown)(...args))
    } catch (e) {
      c.error = e instanceof Error ? e.constructor.name : typeof e
    }
    if (options?.outOfDomain) c.outOfDomain = true
    const override = overrides.get(name)
    if (override) {
      delete c.expected
      delete c.error
      if ('error' in override) c.error = override.error
      else c.expected = encode(override.expected)
      c.corrected = override.corrected
    }
    return c
  })
  for (const name of overrides.keys()) if (!seen.has(name)) throw new Error(`override for a missing case: ${name}`)
  return { args: argNames, cases }
}

/** The vector modules in `dir`, as paths in name order: every `.ts` file except `kit.ts` and `*.test.ts`. */
export function findVectorModules(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true })
    .filter((e) => e.isFile() && e.name.endsWith('.ts') && !e.name.endsWith('.test.ts') && e.name !== 'kit.ts')
    .map((e) => e.name)
    .sort()
    .map((name) => join(dir, name))
}

/** One case per line, so a changed case is one changed line. */
export function render(file: VectorFile): string {
  const lines: string[] = ['{', `  "module": ${JSON.stringify(file.module)},`, `  "constants": ${JSON.stringify(file.constants)},`, '  "functions": {']
  const names = Object.keys(file.functions)
  names.forEach((fnName, i) => {
    const f = file.functions[fnName]
    lines.push(`    ${JSON.stringify(fnName)}: {`, `      "args": ${JSON.stringify(f.args)},`, '      "cases": [')
    for (const [j, c] of f.cases.entries()) lines.push(`        ${JSON.stringify(c)}${j < f.cases.length - 1 ? ',' : ''}`)
    lines.push('      ]', `    }${i < names.length - 1 ? ',' : ''}`)
  })
  lines.push('  }', '}', '')
  return lines.join('\n')
}

/** The number of cases per function, for the export's summary line. */
export function countCases(file: VectorFile): number {
  return Object.values(file.functions).reduce((n, f) => n + f.cases.length, 0)
}

/** Characters whose treatment by `trim()` differs between text libraries; each is put around a token. */
export const EDGE_CHARS: Array<[string, string]> = [
  ['tab', '\t'],
  ['line feed', '\n'],
  ['vertical tab', '\u000b'],
  ['form feed', '\f'],
  ['carriage return', '\r'],
  ['space', ' '],
  ['U+001C', '\u001c'],
  ['U+001F', '\u001f'],
  ['NUL', '\u0000'],
  ['U+0085 next line', '\u0085'],
  ['U+00A0 no-break space', '\u00a0'],
  ['U+1680 ogham space', '\u1680'],
  ['U+180E mongolian vowel separator', '\u180e'],
  ['U+2000 en quad', '\u2000'],
  ['U+200B zero-width space', '\u200b'],
  ['U+2028 line separator', '\u2028'],
  ['U+2029 paragraph separator', '\u2029'],
  ['U+202F narrow no-break space', '\u202f'],
  ['U+205F medium mathematical space', '\u205f'],
  ['U+2060 word joiner', '\u2060'],
  ['U+3000 ideographic space', '\u3000'],
  ['U+FEFF byte order mark', '\ufeff'],
]

/** One case per edge character: `token` with that character on both sides. */
export function aroundEdges(token: string): CaseSpec[] {
  return EDGE_CHARS.map(([label, ch]): CaseSpec => [`${label} around the token`, [`${ch}${token}${ch}`]])
}

/**
 * The byte stream of a name: SHA-256(UTF-8 name, then the block number as 32 bits big-endian) for blocks
 * 0, 1, 2, …, joined. Each call returns the next `length` bytes.
 */
function seededStream(name: string): (length: number) => Uint8Array {
  const prefix = Buffer.from(name, 'utf8')
  const counter = Buffer.alloc(4)
  let block = 0
  let unused = new Uint8Array(0)
  return (length) => {
    const out = new Uint8Array(length)
    let filled = 0
    while (filled < length) {
      if (unused.length === 0) {
        counter.writeUInt32BE(block++)
        unused = createHash('sha256').update(prefix).update(counter).digest()
      }
      const part = unused.subarray(0, length - filled)
      out.set(part, filled)
      filled += part.length
      unused = unused.subarray(part.length)
    }
    return out
  }
}

let seeded = false

/**
 * Runs `fn` with `crypto.getRandomValues` handing out the byte stream of `name`, continuing from call to
 * call, and puts the previous function back when `fn` returns or throws.
 * `fn` must be synchronous: a result with a `then` method is an error. A call inside `fn` is an error too.
 */
export function withSeed<T>(name: string, fn: () => T): T {
  if (seeded) throw new Error(`withSeed is already running: ${name}`)
  const target = globalThis.crypto
  const own = Object.getOwnPropertyDescriptor(target, 'getRandomValues')
  const real = target.getRandomValues
  const next = seededStream(name)
  const fill = <A extends ArrayBufferView>(array: A): A => {
    // The platform function rejects what it must (a float array, more than 65536 bytes) before any seeded byte is used.
    Reflect.apply(real, target, [array])
    new Uint8Array(array.buffer, array.byteOffset, array.byteLength).set(next(array.byteLength))
    return array
  }
  Object.defineProperty(target, 'getRandomValues', { configurable: true, writable: true, value: fill })
  seeded = true
  let result: T
  try {
    result = fn()
  } finally {
    if (own) Object.defineProperty(target, 'getRandomValues', own)
    else Reflect.deleteProperty(target, 'getRandomValues')
    seeded = false
  }
  if (typeof (result as { then?: unknown } | null | undefined)?.then === 'function') {
    // Node ends the process on an unhandled rejection, even when the caller catches the error below.
    Promise.resolve(result).catch(() => {})
    throw new Error(`withSeed takes a synchronous function: ${name}`)
  }
  return result
}

function main(args: string[]): void {
  const [flag, name, count] = args
  if (args.length !== 3 || flag !== '--dump' || !/^\d+$/.test(count) || !Number.isSafeInteger(Number(count))) {
    console.error('ERROR usage: tsx scripts/vectors/kit.ts --dump <name> <n>')
    process.exitCode = 64
    return
  }
  console.log(Buffer.from(seededStream(name)(Number(count))).toString('hex'))
}

function isEntryPoint(): boolean {
  try {
    return realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)
  } catch {
    return false
  }
}

if (isEntryPoint()) main(process.argv.slice(2))
