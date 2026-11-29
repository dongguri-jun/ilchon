/**
 * Writes the reference vectors for the payment, amount, protection and identity rules to spec/vectors/*.json, produced by the
 * implementations in src/. Another implementation of the same rules (the Dart port) must reproduce every case.
 * Also writes spec/vectors/seeded_entropy.json, the first bytes of one seeded random stream.
 *
 *   pnpm vectors          write the files
 *   pnpm check:vectors    fail when the committed files differ from a fresh export
 *
 * The file format and the tagged values are described in spec/vectors/README.md.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { bolt11Vectors } from './vectors/bolt11'
import { identityVectors } from './vectors/identity'
import { countCases, render, type VectorFile, withSeed } from './vectors/kit'
import { moneyVectors } from './vectors/money'
import { onchainVectors } from './vectors/onchain'
import { payVectors } from './vectors/pay'
import { protectionVectors } from './vectors/protection'

const DIR = new URL('../spec/vectors/', import.meta.url)

const files: VectorFile[] = [moneyVectors(), onchainVectors(), bolt11Vectors(), payVectors(), protectionVectors(), identityVectors()]

interface Output {
  name: string
  text: string
  cases: number
  /** What the file holds, for its line of output when checked and when written. */
  checked: string
  written: string
}

function moduleOutput(file: VectorFile): Output {
  const cases = countCases(file)
  const checked = `${cases} cases`
  return { name: `${file.module}.json`, text: render(file), cases, checked, written: `${checked} in ${Object.keys(file.functions).length} functions` }
}

function seededEntropyOutput(name: string, length: number): Output {
  const bytes = withSeed(name, () => crypto.getRandomValues(new Uint8Array(length)))
  const text = `${JSON.stringify({ name, hex: Buffer.from(bytes).toString('hex') })}\n`
  return { name: 'seeded_entropy.json', text, cases: 0, checked: `${length} bytes`, written: `${length} bytes` }
}

const outputs = [...files.map(moduleOutput), seededEntropyOutput('t', 64)]

const check = process.argv.includes('--check')
let stale = 0
let total = 0
for (const { name, text, cases, checked, written } of outputs) {
  const target = new URL(name, DIR)
  total += cases
  if (check) {
    const committed = existsSync(target) ? readFileSync(target, 'utf8') : null
    if (committed !== text) {
      stale++
      console.log(`FAIL spec/vectors/${name} ${committed === null ? 'is missing' : 'differs from a fresh export'}`)
    } else console.log(`PASS spec/vectors/${name} (${checked})`)
  } else {
    mkdirSync(DIR, { recursive: true })
    writeFileSync(target, text)
    console.log(`wrote spec/vectors/${name} (${written})`)
  }
}
if (check && stale > 0) {
  console.log(`\n${stale} file(s) out of date: run pnpm vectors and commit the result`)
  process.exitCode = 1
} else console.log(`\n${total} cases`)
