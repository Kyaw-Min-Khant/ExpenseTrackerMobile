import 'package:expensetracker/core/month.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keys', () {
    expect(monthKey(DateTime(2026, 1, 9)), '2026-01');
    expect(dateKey(DateTime(2026, 10, 5)), '2026-10-05');
  });

  test('addMonths rolls over years', () {
    expect(monthKey(addMonths(DateTime(2026, 12), 1)), '2027-01');
    expect(monthKey(addMonths(DateTime(2026, 1), -1)), '2025-12');
  });

  test('monthRange', () {
    expect(monthRange(DateTime(2026, 10)), (start: '2026-10-01', end: '2026-10-31'));
    expect(monthRange(DateTime(2028, 2)).end, '2028-02-29');
  });

  test('daysLeftInMonth counts today', () {
    expect(daysLeftInMonth(DateTime(2026, 10, 17)), 15);
    expect(daysLeftInMonth(DateTime(2026, 10, 31)), 1);
    expect(daysLeftInMonth(DateTime(2026, 10, 1)), 31);
  });

  test('labels', () {
    expect(monthLabel(DateTime(2026, 10)), 'October 2026');
    expect(shortDate(DateTime(2026, 10, 17)), 'Sat, 17 Oct');
  });
}
