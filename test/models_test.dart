import 'package:expensetracker/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Expense.fromJson', () {
    final e = Expense.fromJson({
      'id': 'e1',
      'userId': 'u1',
      'amount': '5000.00',
      'currency': 'MMK',
      'categoryId': 'c1',
      'category': 'FOOD',
      'paymentMethod': 'CASH',
      'description': 'Lunch with team',
      'spentAt': '2026-10-01',
      'recurringId': null,
    });
    expect(e.amountMinor, 500000);
    expect(e.method, PaymentMethod.cash);
    expect(e.spentAt, DateTime(2026, 10, 1));
    expect(e.category, 'FOOD');
    expect(e.isRecurring, isFalse);
  });

  test('ExpenseInput.toJson', () {
    expect(
      ExpenseInput(
        amountMinor: 500000,
        categoryId: 'c1',
        method: PaymentMethod.kbzPay,
        spentAt: DateTime(2026, 10, 17),
        description: '',
      ).toJson(),
      {'amount': 5000, 'currency': 'MMK', 'categoryId': 'c1', 'paymentMethod': 'KBZ_PAY', 'spentAt': '2026-10-17', 'description': ''},
    );
  });

  test('BudgetWarning.message', () {
    expect(BudgetWarning.fromJson({'category': 'FOOD', 'percentUsed': 85.5, 'exceeded': false}).message,
        'FOOD budget 86% used');
    expect(BudgetWarning.fromJson({'category': null, 'percentUsed': 104.2, 'exceeded': true}).message,
        'Monthly budget exceeded (104%)');
  });

  test('ExpensePage.hasMore', () {
    expect(const ExpensePage(items: [], page: 1, totalPages: 3).hasMore, isTrue);
    expect(const ExpensePage(items: [], page: 3, totalPages: 3).hasMore, isFalse);
    expect(const ExpensePage(items: [], page: 1, totalPages: 0).hasMore, isFalse);
  });

  test('BudgetStatus.fromJson', () {
    final s = BudgetStatus.fromJson({
      'budgetId': 'b1',
      'categoryId': null,
      'category': null,
      'limit': '1000000.00',
      'spent': '680000.00',
      'remaining': '320000.00',
      'percentUsed': 68,
      'exceeded': false,
    });
    expect(s.isOverall, isTrue);
    expect(s.remainingMinor, 32000000);
    expect(s.percentUsed, 68.0);
  });

  test('MonthlyReport.fromJson', () {
    final r = MonthlyReport.fromJson({
      'month': '2026-10',
      'totalIncome': '1200000.00',
      'totalExpense': '680000.00',
      'net': '520000.00',
      'expenseCount': 32,
      'byCategory': [
        {'categoryId': 'c1', 'category': 'FOOD', 'total': '276000.00', 'count': 14},
      ],
      'byPaymentMethod': [
        {'paymentMethod': 'KBZ_PAY', 'total': '352000.00', 'count': 12},
      ],
      'byDay': [
        {'date': '2026-10-16', 'total': '245500.00'},
      ],
    });
    expect(r.totalIncomeMinor, 120000000);
    expect(r.netMinor, 52000000);
    expect(r.byCategory.single, (label: 'FOOD', totalMinor: 27600000, count: 14));
    expect(r.byPaymentMethod.single.label, 'KBZPay');
    expect(r.byDay.single, (date: DateTime(2026, 10, 16), totalMinor: 24550000));
  });
}
