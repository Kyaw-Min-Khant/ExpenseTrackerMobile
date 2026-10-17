import 'package:expensetracker/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseMinor', () {
    expect(parseMinor('5000.00'), 500000);
    expect(parseMinor('5000'), 500000);
    expect(parseMinor('12.5'), 1250);
    expect(parseMinor('-8000.00'), -800000);
  });

  test('parseAmountInput', () {
    expect(parseAmountInput('5,000'), 500000);
    expect(parseAmountInput(' 12.5 '), 1250);
    expect(parseAmountInput('5000.555'), isNull);
    expect(parseAmountInput('0'), isNull);
    expect(parseAmountInput('abc'), isNull);
    expect(parseAmountInput(''), isNull);
  });

  test('api conversions', () {
    expect(toApiString(30000000), '300000.00');
    expect(toApiString(1250), '12.50');
    expect(toApiNumber(500000), 5000);
    expect(toApiNumber(1250), 12.5);
  });

  test('formatMmk', () {
    expect(formatMmk(2133300), '21,333 MMK');
    expect(formatMmk(500050), '5,000.50 MMK');
    expect(formatMmk(-800000), '-8,000 MMK');
    expect(formatMmk(0), '0 MMK');
    expect(formatMmk(100000000), '1,000,000 MMK');
  });

  test('dailyAllowanceMinor floors to whole MMK', () {
    expect(dailyAllowanceMinor(32000000, 15), 2133300);
    expect(dailyAllowanceMinor(50000, 1), 50000);
    expect(dailyAllowanceMinor(-100, 5), 0);
  });
}
