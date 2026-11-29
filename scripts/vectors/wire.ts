/**
 * Vectors for src/lib/marmot/wire: what the app reads from a received `hello` or `chat`, everything it
 * refuses, and the text the engine sends for those two kinds. The other kinds change shape in the port and
 * have hand-written vectors instead.
 */
import { isDeepStrictEqual } from 'node:util'
import type { WireMessage } from '../../src/contracts'
import { parseWireMessage } from '../../src/lib/marmot/wire'
import { type CaseSpec, defineFunction, type VectorFile } from './kit'

const ID = '0123456789abcdef0123456789abcdef'
const CODE = 'fedcba9876543210fedcba9876543210'

const hello = (code: string): WireMessage => ({ t: 'hello', v: 1, code })
const chat = (text: string): WireMessage => ({ t: 'chat', id: ID, text })

/** The text the engine hands to the group for a message. */
const encode = (message: WireMessage): string => JSON.stringify(message)

const json = (value: unknown): string => JSON.stringify(value)
const helloWith = (fields: Record<string, unknown>): string => json({ t: 'hello', v: 1, code: CODE, ...fields })
const chatWith = (fields: Record<string, unknown>): string => json({ t: 'chat', id: ID, text: 'hi', ...fields })

const CONTROLS = String.fromCharCode(...Array.from({ length: 32 }, (_, i) => i))

const ENCODED: Array<[string, WireMessage]> = [
  ['hello: engine shape', hello(CODE)],
  ['hello: empty code', hello('')],
  ['hello: code with a quote and a backslash', hello('a"b\\c')],
  ['chat: engine shape', chat('hi')],
  ['chat: empty text', chat('')],
  ['chat: every control character below U+0020', chat(CONTROLS)],
  ['chat: backspace, form feed, line feed, carriage return and tab', chat('\b\f\n\r\t')],
  ['chat: delete and C1 control characters', chat('\u007f\u0080\u0085\u009f')],
  ['chat: quotes', chat('say "hi"')],
  ['chat: backslashes', chat('C:\\temp\\n')],
  ['chat: slash', chat('https://example.com/a')],
  ['chat: line and paragraph separators', chat('a\u2028b\u2029c')],
  ['chat: no-break space and byte order mark', chat('a\u00a0b\ufeffc')],
  ['chat: unpaired high surrogate', chat('a\ud800b')],
  ['chat: unpaired low surrogate', chat('a\udc00b')],
  ['chat: surrogates in the wrong order', chat('\udc00\ud800')],
  ['chat: unpaired surrogate before a pair', chat('\ud83d\ud83d\ude00')],
  ['chat: unpaired surrogate at the end', chat('a\udbff')],
  ['chat: Korean', chat('안녕하세요, 거래해요')],
  ['chat: Japanese', chat('こんにちは、取引しましょう')],
  ['chat: emoji', chat('\u{1f600} \u{1f469}\u200d\u{1f4bb} \u{1f1f0}\u{1f1f7}')],
  ['chat: text that looks like a message', chat(encode(hello(CODE)))],
]

const ACCEPTED: Array<[string, string]> = [
  ...ENCODED.map(([name, message]): [string, string] => [name, encode(message)]),
  ['hello: code that is not hex', helloWith({ code: 'not a code' })],
  ['hello: code of 300 characters', helloWith({ code: 'c'.repeat(300) })],
  ['hello: v written as 1.0', `{"t":"hello","v":1.0,"code":"${CODE}"}`],
  ['hello: v written as 1e0', `{"t":"hello","v":1e0,"code":"${CODE}"}`],
  ['hello: keys in another order', json({ code: CODE, v: 1, t: 'hello' })],
  ['hello: unknown field is dropped', helloWith({ extra: 'x', nested: { t: 'chat' } })],
  ['hello: reads field is dropped', helloWith({ reads: ['hello', 'chat'] })],
  ['hello: duplicate key t, the later one is hello', `{"t":"chat","v":1,"code":"${CODE}","t":"hello"}`],
  ['hello: duplicate key code, the later one counts', `{"t":"hello","v":1,"code":"first","code":"second"}`],
  ['hello: white space around the JSON', ` \t\r\n${encode(hello(CODE))} \t\r\n`],
  ['hello: spaces between the parts', `{ "t" : "hello" , "v" : 1 , "code" : "${CODE}" }`],
  ['hello: trailing spaces', `${encode(hello(CODE))}${' '.repeat(200)}`],
  ['chat: keys in another order', json({ text: 'hi', id: ID, t: 'chat' })],
  ['chat: unknown field is dropped', chatWith({ extra: 1, v: 2 })],
  ['chat: id of 32 zeros', chatWith({ id: '0'.repeat(32) })],
  ['chat: escaped slash and Unicode escapes', `{"t":"chat","id":"${ID}","text":"\\/\\u0041\\uAC00\\ud83d\\ude00"}`],
  ['chat: escaped unpaired surrogate', `{"t":"chat","id":"${ID}","text":"\\ud800"}`],
  ['chat: escaped NUL', `{"t":"chat","id":"${ID}","text":"\\u0000"}`],
  ['chat: line separator written as it is', `{"t":"chat","id":"${ID}","text":"a\u2028b"}`],
  ['chat: key written with an escape', `{"\\u0074":"chat","id":"${ID}","text":"hi"}`],
  ['chat: duplicate key text, the later one counts', `{"t":"chat","id":"${ID}","text":"first","text":"second"}`],
  ['chat: trailing spaces', `${encode(chat('hi'))}${' '.repeat(200)}`],
]

const REFUSED: Array<[string, string]> = [
  ['reject: empty content', ''],
  ['reject: spaces only', '   '],
  ['reject: plain words', 'hello'],
  ['reject: cut short', `{"t":"hello","v":1,"code":"${CODE}"`],
  ['reject: trailing comma', `{"t":"hello","v":1,"code":"${CODE}",}`],
  ['reject: text after the JSON', `${encode(hello(CODE))}x`],
  ['reject: two objects', `${encode(hello(CODE))}${encode(hello(CODE))}`],
  ['reject: single quotes', `{'t':'hello','v':1,'code':'${CODE}'}`],
  ['reject: key without quotes', `{t:"hello",v:1,code:"${CODE}"}`],
  ['reject: comment', `${encode(hello(CODE))}/* */`],
  ['reject: number with a leading zero', `{"t":"hello","v":01,"code":"${CODE}"}`],
  ['reject: NaN', `{"t":"hello","v":NaN,"code":"${CODE}"}`],
  ['reject: line feed inside a string', `{"t":"chat","id":"${ID}","text":"a\nb"}`],
  ['reject: unknown escape', `{"t":"chat","id":"${ID}","text":"\\x41"}`],
  ['reject: byte order mark before the JSON', `\ufeff${encode(hello(CODE))}`],
  ['reject: no-break space after the JSON', `${encode(hello(CODE))}\u00a0`],
  ['reject: NUL after the JSON', `${encode(hello(CODE))}\u0000`],
  ['reject: array', '[]'],
  ['reject: array holding a hello', `[${encode(hello(CODE))}]`],
  ['reject: null', 'null'],
  ['reject: true', 'true'],
  ['reject: number', '1'],
  ['reject: string holding a hello', json(encode(hello(CODE)))],
  ['reject: empty object', '{}'],
  ['reject: no t', json({ v: 1, code: CODE })],
  ['reject: t is a number', helloWith({ t: 1 })],
  ['reject: t is null', helloWith({ t: null })],
  ['reject: t is an object', helloWith({ t: { t: 'hello' } })],
  ['reject: t is an array', helloWith({ t: ['hello'] })],
  ['reject: duplicate key t, the later one is a number', `{"t":"hello","v":1,"code":"${CODE}","t":5}`],
  ['reject: unknown t', json({ t: 'ping' })],
  ['reject: unknown t with the fields of a chat', chatWith({ t: 'chat2' })],
  ['reject: unknown t offer3', json({ t: 'offer3', id: ID })],
  ['reject: t in another case', helloWith({ t: 'Hello' })],
  ['reject: t with a trailing space', helloWith({ t: 'hello ' })],
  ['reject: hello without v', json({ t: 'hello', code: CODE })],
  ['reject: hello with v 0', helloWith({ v: 0 })],
  ['reject: hello with v -1', helloWith({ v: -1 })],
  ['reject: hello with v 2', helloWith({ v: 2 })],
  ['reject: hello with v 1.5', helloWith({ v: 1.5 })],
  ['reject: hello with v as text', helloWith({ v: '1' })],
  ['reject: hello with v true', helloWith({ v: true })],
  ['reject: hello with v null', helloWith({ v: null })],
  ['reject: hello without a code', json({ t: 'hello', v: 1 })],
  ['reject: hello with code null', helloWith({ code: null })],
  ['reject: hello with a number as code', helloWith({ code: 1 })],
  ['reject: hello with an array as code', helloWith({ code: [CODE] })],
  ['reject: hello with an object as code', helloWith({ code: {} })],
  ['reject: chat without an id', json({ t: 'chat', text: 'hi' })],
  ['reject: chat with id null', chatWith({ id: null })],
  ['reject: chat with a number as id', chatWith({ id: 1 })],
  ['reject: chat with an array as id', chatWith({ id: [ID] })],
  ['reject: chat with an empty id', chatWith({ id: '' })],
  ['reject: chat with an id of 31 characters', chatWith({ id: ID.slice(1) })],
  ['reject: chat with an id of 33 characters', chatWith({ id: `${ID}0` })],
  ['reject: chat with an upper case id', chatWith({ id: ID.toUpperCase() })],
  ['reject: chat with an id that is not hex', chatWith({ id: `g${ID.slice(1)}` })],
  ['reject: chat with a line feed after the id', chatWith({ id: `${ID}\n` })],
  ['reject: chat with a space before the id', chatWith({ id: ` ${ID}` })],
  ['reject: chat without text', json({ t: 'chat', id: ID })],
  ['reject: chat with text null', chatWith({ text: null })],
  ['reject: chat with a number as text', chatWith({ text: 1 })],
  ['reject: chat with an array as text', chatWith({ text: ['hi'] })],
  ['reject: chat with an object as text', chatWith({ text: {} })],
]

/**
 * A `hello` or `chat` padded with spaces to a fixed length (as the body of a JSON string, in bytes) must
 * read back as the same message here, as it must in the port that pads it.
 */
function checkPaddedRead(): void {
  const messages = [hello(CODE), chat('hi'), chat('say "안녕"\n\\ \u{1f600}')]
  for (const message of messages) {
    for (const length of [384, 1536]) {
      const content = encode(message)
      const escaped = Buffer.byteLength(JSON.stringify(content)) - 2
      const padded = content + ' '.repeat(length - escaped)
      if (Buffer.byteLength(JSON.stringify(padded)) - 2 !== length) throw new Error(`padding to ${length} failed: ${content}`)
      if (!isDeepStrictEqual(parseWireMessage(padded), message)) throw new Error(`a padded message reads differently: ${content}`)
    }
  }
}

export function wireVectors(): VectorFile {
  checkPaddedRead()
  const read = (cases: Array<[string, string]>) => cases.map(([name, content]): CaseSpec => [name, [content]])
  return {
    module: 'wire',
    constants: {},
    functions: {
      parseWireMessage: defineFunction(['content'], parseWireMessage, read([...ACCEPTED, ...REFUSED])),
      encode: defineFunction(
        ['message'],
        encode,
        ENCODED.map(([name, message]): CaseSpec => [name, [message]]),
      ),
    },
  }
}
