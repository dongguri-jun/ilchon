import assert from 'node:assert/strict'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { test } from 'node:test'
import { findVectorModules } from './kit'

test('every .ts file is a vector module except kit.ts and *.test.ts', () => {
  const dir = mkdtempSync(join(tmpdir(), 'vector-modules-'))
  try {
    for (const name of ['tiny.ts', 'kit.ts', 'tiny.test.ts', 'notes.md']) writeFileSync(join(dir, name), 'export {}\n')
    assert.deepEqual(findVectorModules(dir), [join(dir, 'tiny.ts')])
  } finally {
    rmSync(dir, { recursive: true })
  }
})
