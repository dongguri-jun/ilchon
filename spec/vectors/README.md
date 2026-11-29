# Reference vectors

Input and result of the amount and payment rules in `src/lib/money`, `src/lib/bolt11`, `src/lib/onchain` and `src/lib/pay`, written by the TypeScript code itself, except where a case is marked `corrected` and in [hand-written files](#hand-written-vectors). Another implementation of the same rules is correct when it gives the same result for every case.

```bash
pnpm vectors         # write the files
pnpm check:vectors   # fail when an exported file differs from a fresh export, or a file is neither exported nor hand-written (part of pnpm check)
```

## Files

One file per module: `<module>.json` is exported from `scripts/vectors/<module>.ts` (see [Adding a module](#adding-a-module)) or [written by hand](#hand-written-vectors). `seeded_entropy.json` is not a module file: see [Seeded random bytes](#seeded-random-bytes).

A file name is lowercase letters and digits joined by single underscores and starts with a letter; the constant in its Dart copy `packages/ilchon_core/test/vectors/<name>.g.dart` is the file name in lowerCamelCase plus `Vectors` (`contact_list.json` gives `contactListVectors`).

```json
{
  "module": "money",
  "constants": { "MAX_MINOR": 999999999999 },
  "functions": {
    "formatMoney": {
      "args": ["minor", "currency"],
      "cases": [
        { "name": "USD 105", "input": { "minor": 105, "currency": "USD" }, "expected": "$1.05" }
      ]
    }
  }
}
```

- `input` maps argument names (in call order, listed in `args`) to values. An argument that is absent was not passed.
- `expected` is what the function returned. A case that threw has `error` (the class name, such as `RangeError`) instead.
- `outOfDomain: true` marks an input the callers never pass (a negative or fractional amount, `NaN`, a non-string). The result is still what the code does today; an implementation may skip these.
- `corrected: "<number>"` marks a case whose `expected` or `error` is not what the TypeScript code does today: it was replaced at export by the result the rules require, and the number names the correction. An implementation must give the replaced result. The Dart test of a function ends its name in `[corrected <number>]` for each correction among its cases. The export sets it through `defineFunction(…, { expectedOverride })` in `scripts/vectors/kit.ts`.
- Cases that take an invoice (`secondsLeft`, `invoiceIssues`) pass the invoice as text: decode it first, then call the function.
- Each case is on one line, so a changed case is one changed line.

## Adding a module

A new exported module is one added file, `scripts/vectors/<module>.ts`. `scripts/export-vectors.ts` finds the modules itself and is not edited.

Every `.ts` file directly in `scripts/vectors/` is a module, except `kit.ts` (the shared pieces) and `*.test.ts`. A module exports a function `vectorFile` that takes no arguments and returns its `VectorFile`, with `module` equal to the file name without `.ts`:

```ts
// scripts/vectors/sample.ts
import { defineFunction, type VectorFile } from './kit'

export function vectorFile(): VectorFile {
  return {
    module: 'sample',
    constants: {},
    functions: { double: defineFunction(['value'], (value: number) => value * 2, [['two', [2]]]) },
  }
}
```

The export fails when a file has no such function or its `module` differs from its name. After adding or changing a module:

1. Run `pnpm vectors`.
2. Run `dart run tool/vectors.dart`.
3. Commit the module, the JSON file and its `.g.dart` copy in the same commit.

## Hand-written vectors

A file with `"source": "spec"` at its top level is written by hand from the case table in the specification, not exported from the TypeScript code. Everything else (`module`, `constants`, `functions`, the cases and their fields such as `error` and `corrected`) has the format above; each `expected` or `error` is the result the table gives.

```json
{
  "module": "spec_sample",
  "source": "spec",
  "constants": {},
  "functions": {
    "double": {
      "args": ["value"],
      "cases": [
        { "name": "two", "input": { "value": 2 }, "expected": 4 }
      ]
    }
  }
}
```

To add or change one:

1. Change the case table in the specification.
2. Change the JSON file to match it.
3. Run `dart run tool/vectors.dart`.
4. Commit the JSON file and its `.g.dart` copy in the same commit.

`pnpm vectors` does not write these files, and `pnpm check:vectors` does not compare them with an export: it prints `skip <file> (source spec)` for each. It fails with `not registered <file>` for a JSON file that has no such mark and that `scripts/export-vectors.ts` does not export. A file the script exports is compared whether or not it carries the mark. The Dart copy is made and checked for freshness the same way for both kinds.

## Seeded random bytes

Where a case needs random bytes, the export runs it inside `withSeed(name, …)` (`scripts/vectors/kit.ts`): `crypto.getRandomValues` then hands out the blocks `SHA-256(UTF-8(name) ‖ u32be(i))` for i = 0, 1, …, joined, each call taking the next bytes. The function given to `withSeed` must be synchronous. `SeededEntropy` in `packages/ilchon_testkit` gives the same bytes for the same name.

`seeded_entropy.json` holds the first 64 bytes of the stream of the name `t`. It is a fixed value: `pnpm vectors` writes it, `pnpm check:vectors` fails when it is missing or differs, and it has no copy in the core tests (the Dart test carries the same hex).

```bash
pnpm -s exec tsx scripts/vectors/kit.ts --dump t 64
```

## Values JSON cannot carry

| Written as | Means |
|---|---|
| `{"$":"NaN"}`, `{"$":"Infinity"}`, `{"$":"-Infinity"}` | the number |
| `{"$":"-0"}` | negative zero |
| `{"$":"undefined"}` | an argument or field that is `undefined`. `null` stays `null` |
| `{"$":"int","value":"9007199254740993"}` | a whole number outside the safe integer range, exact decimal digits. The value is the number the TypeScript code actually held, so it may differ from the number its source text spelled |
| `{"$":"bigint","value":"250000000"}` | a `BigInt` (millisatoshi amounts of invoices) |

Any other number is a plain JSON number. A plain integer is always a safe integer.

## Notes for a port

- Amounts are JavaScript numbers (IEEE doubles). `requestSats`, `satsFor` and `fiatFor` are defined by the order of their floating-point operations: keep that order, and use doubles rather than 64-bit integers where the vectors hold values past 2^53.
- Rounding: `Math.round` rounds halves toward positive infinity (`-2.5` gives `-2`); `toFixed` and `toLocaleString('en-US')` are the formats the expected strings come from.
- Text lengths and `trim()` follow JavaScript: UTF-16 code units, and `trim()` removes the characters in the `around the token` cases and no others.

## Contract

These files are the contract between the TypeScript app and the Dart packages: the Dart tests read the committed copies in `packages/ilchon_core/test/vectors/` (made by `dart run tool/vectors.dart`), and `pnpm check` fails when a copy or a file here is stale.
