/**
 * Writes the reference vectors of every module in scripts/vectors/ to spec/vectors/<module>.json, produced by the
 * implementations in src/. Another implementation of the same rules (the Dart port) must reproduce every case.
 * Also writes spec/vectors/seeded_entropy.json, the first bytes of one seeded random stream.
 *
 *   pnpm vectors          write the files
 *   pnpm check:vectors    fail when an exported file differs from a fresh export, or a file is neither
 *                         exported here nor marked "source": "spec" (written by hand, not compared)
 *
 * The file format and the tagged values are described in spec/vectors/README.md.
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { countCases, findVectorModules, render, type VectorFile, withSeed } from './vectors/kit'

const DIR = new URL('../spec/vectors/', import.meta.url)
const MODULES = fileURLToPath(new URL('./vectors/', import.meta.url))

function refuseModule(name: string, reason: string): never {
  console.log(`ERROR scripts/vectors/${name}.ts ${reason}`)
  process.exit(1)
}

async function vectorFileOf(path: string): Promise<VectorFile> {
  const name = basename(path, '.ts')
  const { vectorFile } = (await import(pathToFileURL(path).href)) as { vectorFile?: () => VectorFile }
  if (typeof vectorFile !== 'function') refuseModule(name, 'does not export a function vectorFile')
  const file = vectorFile()
  // The name check also keeps two modules from writing the same file.
  if (file.module !== name) refuseModule(name, `gives the module "${file.module}", not "${name}"`)
  return file
}

const files: VectorFile[] = []
for (const path of findVectorModules(MODULES)) files.push(await vectorFileOf(path))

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

function otherFiles(): string[] {
  const exported = new Set(outputs.map((o) => o.name))
  return readdirSync(DIR, { withFileTypes: true })
    .filter((e) => !e.isDirectory() && e.name.endsWith('.json') && !exported.has(e.name))
    .map((e) => e.name)
    .sort()
}

/** Why a file this script does not export cannot be accepted as written by hand, or null when it can. */
function refusal(text: string): string | null {
  let file: { source?: unknown } | null
  try {
    file = JSON.parse(text)
  } catch {
    return 'not valid JSON'
  }
  return file?.source === 'spec' ? null : 'not exported by scripts/export-vectors.ts and no "source": "spec"'
}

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
let unregistered = 0
if (check) {
  for (const name of otherFiles()) {
    const reason = refusal(readFileSync(new URL(name, DIR), 'utf8'))
    if (reason === null) console.log(`skip ${name} (source spec)`)
    else {
      unregistered++
      console.log(`ERROR not registered ${name}: ${reason}`)
    }
  }
}
if (stale > 0) console.log(`\n${stale} file(s) out of date: run pnpm vectors and commit the result`)
if (unregistered > 0) console.log(`\n${unregistered} file(s) not registered: add each to the export or mark it as written by hand (spec/vectors/README.md)`)
if (stale > 0 || unregistered > 0) process.exitCode = 1
else console.log(`\n${total} cases`)
