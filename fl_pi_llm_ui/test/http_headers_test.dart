import 'package:fl_pi_llm_ui/src/core/http_headers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isHeaderName accepts RFC 9110 tokens and rejects forbidden transport headers', () {
    expect(HttpHeaderRules.isHeaderName('X-Custom-Header'), isTrue);
    expect(HttpHeaderRules.isHeaderName('Authorization'), isTrue);
    expect(HttpHeaderRules.isHeaderName(''), isFalse);
    expect(HttpHeaderRules.isHeaderName('Bad Name'), isFalse);
    expect(HttpHeaderRules.isHeaderName('X:Bad'), isFalse);

    for (final forbidden in const [
      'Host',
      'host',
      'Content-Length',
      'Transfer-Encoding',
      'Connection',
      'Keep-Alive',
      'TE',
      'Trailer',
      'Upgrade',
      'Proxy-Connection',
    ]) {
      expect(HttpHeaderRules.isHeaderName(forbidden), isFalse, reason: forbidden);
    }
  });

  test('isHeaderValue rejects control characters and non-Latin-1 code units', () {
    expect(HttpHeaderRules.isHeaderValue('Bearer tok_123'), isTrue);
    expect(HttpHeaderRules.isHeaderValue('a\tb'), isTrue);
    expect(HttpHeaderRules.isHeaderValue(''), isFalse);
    expect(HttpHeaderRules.isHeaderValue('   '), isFalse);
    expect(HttpHeaderRules.isHeaderValue('line1\nline2'), isFalse);
    expect(HttpHeaderRules.isHeaderValue('line1\rline2'), isFalse);
    expect(HttpHeaderRules.isHeaderValue('bad\x00value'), isFalse);
    expect(HttpHeaderRules.isHeaderValue('bad\x7fvalue'), isFalse);
    expect(HttpHeaderRules.isHeaderValue('中文令牌'), isFalse);
  });

  test('parseComplete and parseStrict agree on trimmed whitespace/newlines', () {
    const rows = [
      (name: ' X-Token ', value: ' secret\n'),
      (name: '', value: ''),
    ];
    expect(HttpHeaderRules.parseComplete(rows), {'X-Token': 'secret'});
    expect(HttpHeaderRules.parseStrict(rows), {'X-Token': 'secret'});
  });

  test('parseStrict rejects duplicate names case-insensitively while parseComplete keeps the last', () {
    const rows = [
      (name: 'X-Custom', value: 'one'),
      (name: 'x-custom', value: 'two'),
    ];
    expect(HttpHeaderRules.parseStrict(rows), isNull);
    expect(HttpHeaderRules.parseComplete(rows), {'x-custom': 'two'});
  });

  test('merge replaces colliding names case-insensitively', () {
    expect(
      HttpHeaderRules.merge({'x-custom': 'old', 'X-Keep': '1'}, {'X-Custom': 'new'}),
      {'X-Keep': '1', 'X-Custom': 'new'},
    );
  });
}
