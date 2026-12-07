import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/commerce/minor_currency_format.dart';

void main() {
  group('MinorCurrencyFormat', () {
    test('formats whole and fractional amounts exactly', () {
      expect(MinorCurrencyFormat.format(0), '0.00');
      expect(MinorCurrencyFormat.format(1), '0.01');
      expect(MinorCurrencyFormat.format(120), '1.20');
      expect(MinorCurrencyFormat.format(12345), '123.45');
    });

    test('formats the full signed BIGINT range without overflow', () {
      expect(
        MinorCurrencyFormat.format(0x7FFFFFFFFFFFFFFF),
        '92233720368547758.07',
      );
      expect(
        MinorCurrencyFormat.format(-0x7FFFFFFFFFFFFFFF),
        '-92233720368547758.07',
      );
      expect(
        MinorCurrencyFormat.format(-0x8000000000000000),
        '-92233720368547758.08',
      );
    });
  });
}
