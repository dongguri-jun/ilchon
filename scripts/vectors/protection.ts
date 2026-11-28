/**
 * Vectors for the protection rules: which PINs checkPin refuses (src/lib/vault), the wait after wrong
 * PINs (src/lib/store), which links leave for another app and what the relock watch does over a series
 * of page events (src/engine/relock).
 *
 * checkPin: `expected` is null for an allowed PIN and the code of the thrown error for a refused one.
 *
 * relock: `events` maps "0", "1", … to the events in order. Each event carries `on` (the method of the
 * watch, or "timer" for a wait running out, named in `timer`), the clock `now` and what the page reports
 * at that moment. `expected` holds per event the calls the watch made, in order: "lock", "cover",
 * "uncover", "set <timer> <ms>" and "cancel <timer>".
 */
import { createRelockWatch, FOCUS_WAIT_MS, handsOffHref, TAP_GRACE_MS } from '../../src/engine/relock'
import { waitAfter } from '../../src/lib/store'
import { checkPin } from '../../src/lib/vault'
import { type CaseSpec, defineFunction, type VectorFile } from './kit'

function pinRefusal(pin: string): string | null {
  try {
    checkPin(pin)
    return null
  } catch (e) {
    if (e instanceof Error && e.message === 'weak-pin') return e.message
    throw e
  }
}

const REPEATED = Array.from({ length: 10 }, (_, d) => String(d).repeat(6))
const RUNS_UP = ['012345', '123456', '234567', '345678', '456789']
const RUNS_DOWN = ['987654', '876543', '765432', '654321', '543210']
const REFUSED = [...REPEATED, ...RUNS_UP, ...RUNS_DOWN]

/** Fails the export unless, of all six-digit PINs, exactly the ones listed above are refused. */
function assertOnlyListedPinsRefused(): void {
  const refused: string[] = []
  for (let n = 0; n < 1_000_000; n++) {
    const pin = String(n).padStart(6, '0')
    if (pinRefusal(pin) !== null) refused.push(pin)
  }
  const listed = [...REFUSED].sort()
  if (refused.join() !== listed.join()) throw new Error(`checkPin refuses ${refused.length} six-digit PINs, not the ${listed.length} listed`)
}

const ALLOWED: Array<[string, string]> = [
  ['a mixed PIN', '482916'],
  ['a run up broken by the last digit', '012346'],
  ['a run up broken by the first digit', '023456'],
  ['a run down broken by the last digit', '987653'],
  ['one digit differs at the end', '111112'],
  ['one digit differs at the start', '100000'],
  ['zeros and a one', '000001'],
  ['a run up that wraps from 9 to 0', '567890'],
  ['a run up that wraps in the middle', '890123'],
  ['a run down that wraps from 0 to 9', '210987'],
  ['even digits upwards', '024689'],
  ['odd digits downwards', '975319'],
  ['two digits alternating', '121212'],
  ['three digits twice', '123123'],
  ['up then down', '123210'],
  ['two groups of equal digits', '111222'],
]

const MALFORMED: Array<[string, string]> = [
  ['empty', ''],
  ['5 digits', '48291'],
  ['7 digits', '4829163'],
  ['full-width digits', '４８２９１６'],
  ['one full-width digit', '48291６'],
  ['Arabic-Indic digits', '٤٨٢٩١٦'],
  ['a letter', '48291a'],
  ['a leading space', ' 482916'],
  ['a trailing newline', '482916\n'],
  ['a minus sign', '-48291'],
  ['a decimal point', '4829.6'],
]

const PIN_CASES: CaseSpec[] = [
  ['PR-V-1: exactly 20 six-digit PINs are refused, 000000 being one', ['000000']],
  ...REFUSED.map((pin): CaseSpec => [`checkPin reject: ${pin}`, [pin]]),
  ...ALLOWED.map(([n, pin]): CaseSpec => [`checkPin allow: ${n}`, [pin]]),
  ...MALFORMED.map(([n, pin]): CaseSpec => [`checkPin format: ${n}`, [pin]]),
  ['checkPin format: a number', [482916], { outOfDomain: true }],
  ['checkPin format: null', [null], { outOfDomain: true }],
]

const WAIT_CASES: CaseSpec[] = Array.from({ length: 13 }, (_, f): CaseSpec => [`waitAfter: ${f}`, [f]])

const HREFS: Array<[string, string | null | undefined]> = [
  ['lightning:', 'lightning:lnbc1m1qqqq'],
  ['bitcoin:', 'bitcoin:bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4?amount=0.001'],
  ['intent:', 'intent://pay#Intent;scheme=lightning;end'],
  ['mailto:', 'mailto:someone@example.com'],
  ['tel:', 'tel:+821000000000'],
  ['upper case LIGHTNING:', 'LIGHTNING:LNBC1M1QQQQ'],
  ['mixed case BitCoin:', 'BitCoin:bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4'],
  ['a scheme with nothing after it', 'lightning:'],
  ['a scheme with digits, +, - and .', 'web+app-1.x:open'],
  ['a one-letter scheme', 'c:\\file'],
  ['a scheme that starts like http', 'httpx://example.com'],
  ['leading whitespace before lightning:', ' \t\nlightning:lnbc1'],
  ['a leading no-break space before bitcoin:', '\u00a0bitcoin:addr'],
  ['http', 'http://example.com'],
  ['https', 'https://example.com/a:b'],
  ['upper case HTTPS', 'HTTPS://EXAMPLE.COM'],
  ['blob', 'blob:https://example.com/0000'],
  ['data', 'data:text/plain,hello'],
  ['about', 'about:blank'],
  ['javascript', 'javascript:void(0)'],
  ['mixed case JavaScript', 'JavaScript:void(0)'],
  ['leading whitespace before https', '  https://example.com'],
  ['empty', ''],
  ['null', null],
  ['undefined', undefined],
  ['only spaces', '   '],
  ['an in-page link', '#section'],
  ['an in-page link with a colon', '#a:b'],
  ['a relative path', 'pay/lightning'],
  ['a relative path with a colon after a slash', './lightning:lnbc1'],
  ['a root path', '/trade'],
  ['a protocol-relative link', '//example.com/x'],
  ['a query with a colon', '?to=lightning:lnbc1'],
  ['a word without a colon', 'lightning'],
  ['a colon first', ':lightning'],
  ['a digit first', '1lightning:lnbc1'],
  ['a space inside the scheme', 'light ning:lnbc1'],
  ['a space before the colon', 'lightning :lnbc1'],
  ['an underscore in the scheme', 'my_app:open'],
  ['a percent-encoded colon', 'lightning%3Alnbc1'],
  ['a non-ASCII letter in the scheme', 'l\u0131ghtning:lnbc1'],
  ['a full-width colon', 'lightning\uff1alnbc1'],
]

type Timer = 'lock' | 'focus'

interface PageEvent {
  on: 'hide' | 'show' | 'blur' | 'focus' | 'tap' | 'touch' | 'timer'
  now: number
  armed: boolean
  minutes: 1 | 5 | 15 | 30
  hidden: boolean
  focused: boolean
  blurCovers: boolean
  handsOff?: boolean
  timer?: Timer
}

function relock(events: Record<string, PageEvent>): string[][] {
  let at = events['0']
  let calls: string[] = []
  const live = new Map<Timer, () => void>()
  const watch = createRelockWatch({
    now: () => at.now,
    setTimer: (fn, ms) => {
      const timer: Timer = ms === FOCUS_WAIT_MS ? 'focus' : 'lock'
      if (live.has(timer)) throw new Error(`a second ${timer} timer`)
      live.set(timer, fn)
      calls.push(`set ${timer} ${ms}`)
      return timer
    },
    clearTimer: (handle) => {
      live.delete(handle as Timer)
      calls.push(`cancel ${handle as Timer}`)
    },
    armed: () => at.armed,
    minutes: () => at.minutes,
    hidden: () => at.hidden,
    lock: () => void calls.push('lock'),
    cover: () => void calls.push('cover'),
    uncover: () => void calls.push('uncover'),
    focused: () => at.focused,
    blurCovers: () => at.blurCovers,
  })
  return Object.values(events).map((event) => {
    at = event
    calls = []
    if (event.on === 'timer') {
      const fire = live.get(event.timer!)
      if (!fire) throw new Error(`no ${event.timer} timer to run out`)
      live.delete(event.timer!)
      fire()
    } else if (event.on === 'tap') watch.tap(event.handsOff)
    else watch[event.on]()
    return calls
  })
}

const START = Date.UTC(2026, 10, 13, 9)
const SECOND = 1_000
const MINUTE = 60 * SECOND

type Change = Partial<Omit<PageEvent, 'on' | 'now'>>

/** An event `ms` after the start, on an armed touch device in view with focus unless changed. */
const event = (on: PageEvent['on'], ms: number, change: Change = {}): PageEvent => ({
  on,
  now: START + ms,
  armed: true,
  minutes: 5,
  hidden: false,
  focused: true,
  blurCovers: true,
  ...change,
})
const hide = (ms: number, change: Change = {}) => event('hide', ms, { hidden: true, focused: false, ...change })
const show = (ms: number, change: Change = {}) => event('show', ms, change)
const blur = (ms: number, change: Change = {}) => event('blur', ms, { focused: false, ...change })
const focus = (ms: number, change: Change = {}) => event('focus', ms, change)
const touch = (ms: number, change: Change = {}) => event('touch', ms, change)
const tap = (ms: number, handsOff = false, change: Change = {}) => event('tap', ms, { handsOff, ...change })
const lockRunsOut = (ms: number, change: Change = {}) => event('timer', ms, { timer: 'lock', hidden: true, focused: false, ...change })
const focusRunsOut = (ms: number, change: Change = {}) => event('timer', ms, { timer: 'focus', focused: false, ...change })
/** A return before the page has focus. */
const unfocused = (ms: number, change: Change = {}) => show(ms, { focused: false, ...change })

/** Leaving and coming back `away` later with the auto-lock time `minutes`. */
const trip = (minutes: PageEvent['minutes'], away: number) => [hide(0, { minutes }), show(away, { minutes })]

const SERIES: Array<[string, PageEvent[]]> = [
  ['hide while armed covers and starts the lock wait', [hide(0)]],
  ['hide while not armed does nothing, and the return only uncovers', [hide(0, { armed: false }), show(60 * MINUTE, { armed: false })]],
  ['a second hide covers again and keeps the first moment', [hide(0), hide(3 * MINUTE), show(5 * MINUTE)]],
  ['back at once', trip(5, 0)],
  ['back 1 ms before 5 minutes', trip(5, 5 * MINUTE - 1)],
  ['back at exactly 5 minutes locks', trip(5, 5 * MINUTE)],
  ['back 1 ms after 5 minutes locks', trip(5, 5 * MINUTE + 1)],
  ['back 1 ms before 1 minute', trip(1, MINUTE - 1)],
  ['back at exactly 1 minute locks', trip(1, MINUTE)],
  ['back 1 ms before 15 minutes', trip(15, 15 * MINUTE - 1)],
  ['back at exactly 15 minutes locks', trip(15, 15 * MINUTE)],
  ['back 1 ms before 30 minutes', trip(30, 30 * MINUTE - 1)],
  ['back at exactly 30 minutes locks', trip(30, 30 * MINUTE)],
  ['the clock went back by 1 ms locks', trip(5, -1)],
  ['the time chosen at the return decides: 30 changed to 1', [hide(0, { minutes: 30 }), show(2 * MINUTE, { minutes: 1 })]],
  ['the time chosen at the return decides: 1 changed to 30', [hide(0, { minutes: 1 }), show(2 * MINUTE, { minutes: 30 })]],
  ['not armed any more at the return: no lock', [hide(0), show(60 * MINUTE, { armed: false })]],
  ['each trip counts from its own start', [...trip(5, 4 * MINUTE), hide(5 * MINUTE), show(9 * MINUTE)]],
  [
    'the lock wait runs out while hidden: locks, and nothing after that does anything',
    [hide(0), lockRunsOut(5 * MINUTE), hide(5 * MINUTE), show(6 * MINUTE), blur(6 * MINUTE), focus(6 * MINUTE), tap(6 * MINUTE), touch(6 * MINUTE)],
  ],
  ['a lock on return: nothing after it does anything', [...trip(5, 5 * MINUTE), hide(6 * MINUTE), show(20 * MINUTE), blur(20 * MINUTE), touch(20 * MINUTE)]],
  ['the lock wait runs out with the page in view: no lock, the return still locks', [hide(0), lockRunsOut(5 * MINUTE, { hidden: false }), show(5 * MINUTE)]],
  ['the lock wait runs out while not armed: no lock', [hide(0), lockRunsOut(5 * MINUTE, { armed: false }), show(6 * MINUTE, { armed: false })]],
  ['after a lock wait that did not lock, a new hide starts no second wait', [hide(0), lockRunsOut(5 * MINUTE, { armed: false }), hide(6 * MINUTE), show(7 * MINUTE)]],
  ['a return without a hide uncovers', [show(0)]],
  ['a return without focus waits, then focus uncovers', [hide(0), unfocused(SECOND), focus(SECOND + 100)]],
  ['a return without focus waits, then the wait runs out and uncovers', [hide(0), unfocused(SECOND), focusRunsOut(2 * SECOND), focus(3 * SECOND)]],
  ['a return without focus, then a touch uncovers', [hide(0), unfocused(SECOND), touch(SECOND + 100, { focused: false })]],
  ['a return without focus, then a tap uncovers', [hide(0), unfocused(SECOND), tap(SECOND + 100)]],
  ['a second return without focus restarts the wait', [hide(0), unfocused(SECOND), unfocused(SECOND + 500)]],
  ['a second return with focus ends the wait', [hide(0), unfocused(SECOND), show(SECOND + 500)]],
  ['leaving again during the wait for focus', [hide(0), unfocused(SECOND), hide(SECOND + 500), show(2 * SECOND)]],
  [
    'hidden but not armed during the wait for focus: nothing uncovers until in view',
    [hide(0), unfocused(SECOND), hide(SECOND + 100, { armed: false }), focus(SECOND + 200, { hidden: true }), focusRunsOut(2 * SECOND, { hidden: true }), touch(3 * SECOND)],
  ],
  ['a blur covers and focus uncovers', [blur(0), focus(SECOND)]],
  ['a blur covers and a touch uncovers', [blur(0), touch(SECOND, { focused: false })]],
  ['a blur covers and a tap uncovers', [blur(0), tap(SECOND)]],
  ['a blur, then leaving and a short trip', [blur(0), hide(100), focus(200), show(40 * SECOND)]],
  ['a blur, then leaving for the whole auto-lock time', [blur(0), hide(100), show(100 + 5 * MINUTE)]],
  ['a blur on a desktop does nothing', [blur(0, { blurCovers: false }), focus(SECOND, { blurCovers: false })]],
  ['a blur while not armed does nothing', [blur(0, { armed: false }), focus(SECOND, { armed: false })]],
  ['a blur while the page is hidden does nothing', [blur(0, { hidden: true })]],
  ['a blur between a hide and the return does nothing', [hide(0), blur(100), focus(200), touch(300)]],
  ['a blur at the same moment as a tap does not cover', [tap(0), blur(0)]],
  [`a blur ${TAP_GRACE_MS - 1} ms after a tap does not cover`, [tap(0), blur(TAP_GRACE_MS - 1)]],
  [`a blur ${TAP_GRACE_MS} ms after a tap covers`, [tap(0), blur(TAP_GRACE_MS)]],
  ['a blur after the clock went back before the last tap covers', [tap(0), blur(-1)]],
  ['a blur right after a tap on a link to another app covers', [tap(0, true), blur(1)]],
  ['a tap on a link to another app ends the grace of the tap before it', [tap(0), tap(100, true), blur(200)]],
  ['a touch starts no grace', [touch(0), blur(1)]],
  ['the grace counts from the latest tap', [tap(0), tap(800), blur(1_500)]],
  ['focus, a touch and a tap with no cover do nothing', [focus(0), touch(1), tap(2)]],
]

export function protectionVectors(): VectorFile {
  assertOnlyListedPinsRefused()
  const functions: VectorFile['functions'] = {
    checkPin: defineFunction(['pin'], pinRefusal, PIN_CASES),
    waitAfter: defineFunction(['failures'], waitAfter, WAIT_CASES),
    handsOffHref: defineFunction(
      ['href'],
      handsOffHref,
      HREFS.map(([n, href]): CaseSpec => [`scheme: ${n}`, [href]]),
    ),
    relock: defineFunction(
      ['events'],
      relock,
      SERIES.map(([n, events]): CaseSpec => [`relock: ${n}`, [Object.fromEntries(events.entries())]]),
    ),
  }
  // None of these results is a throw: one here means a broken scenario, not a vector.
  for (const { cases } of Object.values(functions)) {
    for (const c of cases) if (c.error !== undefined) throw new Error(`${c.name} threw ${c.error}`)
  }
  return { module: 'protection', constants: { TAP_GRACE_MS, FOCUS_WAIT_MS }, functions }
}
