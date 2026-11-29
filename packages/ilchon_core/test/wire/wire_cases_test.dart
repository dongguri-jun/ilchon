@Tags(['web', 'zone-pending-vec-wire'])
library;

import 'dart:convert';

import 'package:ilchon_core/ilchon_core.dart' show Currency;
import 'package:ilchon_core/src/domain/wire/wire.dart';
import 'package:test/test.dart';

const _id = '0123456789abcdef0123456789abcdef';
const _offerId = 'fedcba9876543210fedcba9876543210';
const _maxN = 9007199254740991;

/// The size notices are padded to.
const _noticeSize = 384;

/// The size a chat is padded to a multiple of.
const _chatUnit = 1536;

const _kinds = {'hello', 'offer', 'withdraw', 'chat', 'done', 'push', 'reads'};

const _methodSets = <MethodSet>[
  {PayMethod.lightning},
  {PayMethod.onchain},
  {PayMethod.lightning, PayMethod.onchain},
];

/// The example invoice of the BOLT 11 specification for 2500 micro-bitcoin.
const _invoice =
    'lnbc2500u1pvjluezsp5zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zyg3zygspp5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyq'
    'cyq5rqwzqfqypqdq5xysxxatsyp3k7enxv4jsxqzpu9qrsgquk0rl77nj30yxdy8j9vdx85fkpmdla2087ne0xh8nhedh8w27kyke0lp53ut353s06'
    'fv3qfegext0eh0ymjpf39tuven09sam30g4vgpfna3rh';

/// The example mainnet address of BIP 173.
const _address = 'bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4';

OfferMsg _offer({
  num n = 2,
  Side side = Side.sell,
  Currency currency = Currency.krw,
  num amountMinor = 150000,
  num feePct = 1.5,
  MethodSet methods = const {PayMethod.lightning},
  num createdAt = 1700000000000,
}) => OfferMsg(
  WireOfferNotice(
    id: _id,
    n: n,
    side: side,
    currency: currency,
    amountMinor: amountMinor,
    feePct: feePct,
    methods: methods,
    createdAt: createdAt,
  ),
);

Done _done({num amountMinor = 150000, Currency currency = Currency.krw}) =>
    Done(id: _id, offerId: _offerId, amountMinor: amountMinor, currency: currency);

Chat _chat(String text) => Chat(id: _id, text: text);

final _shortestOffer = _offer(
  n: 1,
  side: Side.buy,
  amountMinor: 1,
  feePct: 0,
  methods: const {PayMethod.onchain},
  createdAt: 0,
);

final _longestOffer = _offer(
  n: _maxN,
  amountMinor: 999999999999,
  feePct: -0.0000012345678901234567,
  methods: _methodSets.last,
  createdAt: 9999999999999,
);

List<OfferMsg> _offerCombinations() => [
  for (final currency in Currency.values)
    for (final side in Side.values)
      for (final methods in _methodSets) _offer(currency: currency, side: side, methods: methods),
];

List<Withdraw> _withdraws() => const [Withdraw(id: _id, n: 1), Withdraw(id: _id, n: _maxN)];

List<Done> _dones() => [
  for (final currency in Currency.values)
    for (final amount in const [1, 999999999999]) _done(amountMinor: amount, currency: currency),
];

/// The length of a message before it is padded.
int _unpadded(WireMessage message) => escapedLen(encodeWire(message));

/// The length of a message as it is sent.
int _sent(WireMessage message) => escapedLen(padWire(message));

/// A chat whose length before padding is [length].
Chat _chatOfLength(int length) => _chat('a' * (length - _unpadded(_chat(''))));

List<Chat> _chats() => [
  for (final length in const [1, 383, 384, 385]) _chat('a' * length),
  for (final length in const [383, 384, 385, _chatUnit, _chatUnit + 1, 2 * _chatUnit, 2 * _chatUnit + 1])
    _chatOfLength(length),
  _chat(_invoice),
  _chat(_address),
  _chat('입금 주소예요: $_address'),
];

List<Chat> _escapingChats() => [
  _chat('a' * 60),
  _chat('${'a' * 20}${'"' * 20}'),
  _chat('\n' * 40),
  _chat('\u0001' * 40),
];

int _utf8Length(String text) => utf8.encode(text).length;

int _nextMultiple(int length, int unit) => (length + unit - 1) ~/ unit * unit;

void main() {
  test('W-LEN-hello', () {
    for (final code in [_id, _offerId, '0' * 32]) {
      expect(_utf8Length(encodeWire(Hello(code))), 61);
    }
  });

  test('W-LEN-withdraw', () {
    expect(_utf8Length(encodeWire(const Withdraw(id: _id, n: 1))), 62);
    expect(_utf8Length(encodeWire(const Withdraw(id: _id, n: _maxN))), 77);
  });

  test('W-NEW-1', () {
    expect(
      encodeWire(_done(amountMinor: 1000.0)),
      '{"t":"done","id":"$_id","offerId":"$_offerId","amountMinor":1000,"currency":"KRW"}',
    );
    expect(encodeWire(_offer(amountMinor: 1000.0)), contains('"amountMinor":1000,'));
  });

  test('W-ESC-1', () {
    const table = {
      '"': 2,
      r'\': 2,
      '\u0008': 2,
      '\u000c': 2,
      '\u000a': 2,
      '\u000d': 2,
      '\u0009': 2,
      '\u0000': 6,
      '\u001f': 6,
      '\u007f': 1,
      '/': 1,
      ' ': 3,
      '가': 3,
      '\u{1f600}': 4,
    };

    expect({for (final character in table.keys) character: escapedLen(character)}, table);
  });

  test('W-PAD-offer', () {
    expect(_unpadded(_shortestOffer), 180);
    expect(_unpadded(_longestOffer), 257);
    for (final offer in [_shortestOffer, _longestOffer, ..._offerCombinations()]) {
      expect(_sent(offer), _noticeSize, reason: encodeWire(offer));
    }
  });

  test('W-PAD-withdraw', () {
    expect([for (final withdraw in _withdraws()) _unpadded(withdraw)], [72, 87]);
    expect([for (final withdraw in _withdraws()) _sent(withdraw)], [_noticeSize, _noticeSize]);
  });

  test('W-PAD-done', () {
    expect(_unpadded(_done(amountMinor: 1)), 148);
    expect(_unpadded(_done(amountMinor: 999999999999)), 159);
    for (final done in _dones()) {
      expect(_sent(done), _noticeSize, reason: encodeWire(done));
    }
  });

  test('W-PAD-chat', () {
    for (final length in const [1, 383, 384, 385]) {
      expect(_sent(_chat('a' * length)), _chatUnit, reason: 'text of $length');
    }
    for (final length in const [383, 384, 385, _chatUnit]) {
      expect(_sent(_chatOfLength(length)), _chatUnit, reason: 'message of $length');
    }
    for (final text in const [_invoice, _address, '입금 주소예요: $_address']) {
      expect(_unpadded(_chat(text)), lessThanOrEqualTo(_chatUnit), reason: text);
      expect(_sent(_chat(text)), _chatUnit, reason: text);
    }
    expect(_sent(_chatOfLength(_chatUnit + 1)), 2 * _chatUnit);
    expect(_sent(_chatOfLength(2 * _chatUnit)), 2 * _chatUnit);
    expect(_sent(_chatOfLength(2 * _chatUnit + 1)), 3 * _chatUnit);
  });

  test('W-PAD-escape', () {
    expect(_sent(_offer(methods: _methodSets.first)), _noticeSize);
    expect(_sent(_offer(methods: _methodSets.last)), _noticeSize);

    final [plain, quoted, lineFeeds, controls] = _escapingChats();
    expect(_utf8Length(encodeWire(plain)), _utf8Length(encodeWire(quoted)));
    expect(_sent(plain), _chatUnit);
    expect(_sent(quoted), _chatUnit);
    expect(_utf8Length(padWire(plain)), isNot(_utf8Length(padWire(quoted))));

    expect(_unpadded(controls) - _unpadded(_chat('')), 40 * 7);
    expect(_sent(lineFeeds), _chatUnit);
    expect(_sent(controls), _chatUnit);

    expect(_sent(_offer()), _noticeSize);
    expect(_sent(const Withdraw(id: _id, n: 2)), _noticeSize);
    expect(_sent(_done()), _noticeSize);
    expect(_sent(_chat('a')), _chatUnit);
  });

  test('W-PAD-roundtrip', () {
    final messages = <WireMessage>[
      const Hello(_offerId),
      _shortestOffer,
      _longestOffer,
      ..._offerCombinations(),
      ..._withdraws(),
      ..._dones(),
      ..._chats(),
      ..._escapingChats(),
      _chat('say "안녕"\n\\ \u{1f600}'),
      _chat('ends in spaces   '),
    ];

    for (final message in messages) {
      expect(decodeWire(padWire(message)), message, reason: encodeWire(message));
    }
  });

  test('W-PAD-over', () {
    for (final fits in ['a' * _noticeSize, '"' * (_noticeSize ~/ 2)]) {
      expect(padNotice(fits), fits);
    }
    for (final over in ['a' * (_noticeSize + 1), '${'"' * (_noticeSize ~/ 2)}a']) {
      expect(() => padNotice(over), throwsArgumentError, reason: over);
    }
  });

  test('W-5', () {
    final notices = <WireMessage>[
      _offer(),
      _shortestOffer,
      _longestOffer,
      ..._offerCombinations(),
      for (final amount in const [1, 150000, 999999999999]) _offer(amountMinor: amount),
      for (final premium in const [-50, -0.0, 0.1, 2.75, 50, 1e-7, 0.30000000000000004]) _offer(feePct: premium),
      for (final time in const [0, 1700000000000, 9999999999999]) _offer(createdAt: time),
      for (final n in const [1, 1000, _maxN]) _offer(n: n),
      ..._withdraws(),
      ..._dones(),
    ];
    for (final notice in notices) {
      expect(_sent(notice), _noticeSize, reason: encodeWire(notice));
      expect(decodeWire(padWire(notice)), notice);
    }

    final chats = [
      _chat(''),
      for (var length = 1; length <= 4 * _chatUnit; length += 97) _chat('a' * length),
      for (var count = 1; count <= 800; count += 53) _chat('"\n\u0001가' * count),
      ..._chats(),
    ];
    for (final chat in chats) {
      expect(_sent(chat), _nextMultiple(_unpadded(chat), _chatUnit), reason: encodeWire(chat));
      expect(decodeWire(padWire(chat)), chat);
    }
  });

  test('W-6', () {
    final characters = [
      for (var code = 0; code < 0x80; code++) String.fromCharCode(code),
      for (final code in const [0x80, 0x7ff, 0x800, 0x2028, 0x2029, 0xac00, 0xfeff, 0xffff, 0x10000, 0x1f600, 0x10ffff])
        String.fromCharCode(code),
    ];

    for (final text in ['', ...characters, characters.join(), characters.reversed.join() * 3]) {
      expect(escapedLen(text), _utf8Length(jsonEncode(text)) - 2, reason: jsonEncode(text));
    }
  });

  test('W-VER-1', () {
    const current = Reads(_kinds);
    expect(decodeWire(encodeWire(current)), current);
    expect(_sent(current), _noticeSize);
    expect(decodeWire(padWire(current)), current);

    for (final reads in ['null', '"hello"', '1', '{"hello":true}', '["hello",1]', '["hello",null]', '[["hello"]]']) {
      expect(decodeWire('{"t":"reads","reads":$reads}'), isNull, reason: reads);
    }
    expect(decodeWire('{"t":"reads"}'), isNull);
    expect(decodeWire('{"t":"reads","reads":["hello","offer2"]}'), const Reads({'hello', 'offer2'}));

    final long = Reads({..._kinds, for (var i = 0; i < 100; i++) 'future$i'});
    expect(_unpadded(long), greaterThan(2 * _noticeSize));
    expect(_sent(long), _nextMultiple(_unpadded(long), _noticeSize));
    expect(decodeWire(padWire(long)), long);

    const hello = Hello(_offerId);
    final encoded = encodeWire(hello);
    expect(_utf8Length(encoded), 61);
    expect(encoded, isNot(contains('reads')));
    expect(decodeWire('{"t":"hello","v":1,"code":"$_offerId","reads":["hello","chat"]}'), hello);
  });

  test('W-VER-2', () {
    expect(decodeWire('{"t":"offer3"}'), const UnknownWire('offer3'));
    expect(decodeWire('{"t":"offer3","id":"$_id","n":1,"v":3,"text":"not read"}'), const UnknownWire('offer3'));
    expect(decodeWire('{"t":"hello","v":2,"code":"$_offerId"}'), const UnknownWire('hello', v: 2));
    expect(decodeWire('{"t":"hello","v":2}'), const UnknownWire('hello', v: 2));

    for (final broken in [
      '{"t":"offer3"',
      '[{"t":"offer3"}]',
      '{"v":2}',
      '{"t":3}',
      '{"t":{}}',
      '{"t":["offer3"]}',
      '{"t":null}',
    ]) {
      expect(decodeWire(broken), isNull, reason: broken);
    }
  });
}
