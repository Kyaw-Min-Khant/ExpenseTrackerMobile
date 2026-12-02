// Category, Expense, Budget, report models. Amounts are int minor units.
import '../core/money.dart';
import '../core/month.dart';

enum PaymentMethod {
  cash('CASH', 'Cash'),
  kbzPay('KBZ_PAY', 'KBZPay'),
  ayaPay('AYA_PAY', 'AYA Pay'),
  online('ONLINE_PAYMENT', 'Online');

  const PaymentMethod(this.api, this.label);
  final String api, label;

  static PaymentMethod fromApi(String? s) => values.firstWhere((m) => m.api == s, orElse: () => cash);
}

typedef Json = Map<String, dynamic>;

DateTime _date(Object? s) => DateTime.parse((s as String).substring(0, 10));
double _num(Object? n) => (n as num).toDouble();

class Category {
  Category.fromJson(Json j)
      : id = j['id'] as String,
        name = j['name'] as String,
        description = j['description'] as String?,
        isDefault = j['userId'] == null;

  final String id, name;
  final String? description;
  final bool isDefault;
}

class Expense {
  Expense.fromJson(Json j)
      : id = j['id'] as String,
        amountMinor = parseMinor(j['amount'] as String),
        categoryId = j['categoryId'] as String,
        category = j['category'] as String,
        method = PaymentMethod.fromApi(j['paymentMethod'] as String?),
        description = j['description'] as String?,
        spentAt = _date(j['spentAt']),
        recurringId = j['recurringId'] as String?;

  final String id, categoryId, category;
  final int amountMinor;
  final PaymentMethod method;
  final String? description, recurringId;
  final DateTime spentAt;

  bool get isRecurring => recurringId != null;
}

class ExpenseInput {
  const ExpenseInput({
    required this.amountMinor,
    required this.categoryId,
    required this.method,
    required this.spentAt,
    this.description,
  });

  final int amountMinor;
  final String categoryId;
  final PaymentMethod method;
  final DateTime spentAt;
  final String? description;

  Json toJson() => {
        'amount': toApiNumber(amountMinor),
        'currency': 'MMK',
        'categoryId': categoryId,
        'paymentMethod': method.api,
        'spentAt': dateKey(spentAt),
        // Sent even when empty so an edit can clear the note (PUT only updates fields it receives).
        if (description != null) 'description': description!.trim(),
      };
}

class ExpensePage {
  const ExpensePage({required this.items, required this.page, required this.totalPages});

  final List<Expense> items;
  final int page, totalPages;

  bool get hasMore => page < totalPages;
}

class Budget {
  Budget.fromJson(Json j)
      : id = j['id'] as String,
        categoryId = j['categoryId'] as String?,
        category = j['category'] as String?,
        amountMinor = parseMinor(j['amount'] as String);

  final String id;
  final String? categoryId, category;
  final int amountMinor;

  bool get isOverall => categoryId == null;
}

class BudgetStatus {
  BudgetStatus.fromJson(Json j)
      : budgetId = j['budgetId'] as String,
        categoryId = j['categoryId'] as String?,
        category = j['category'] as String?,
        limitMinor = parseMinor(j['limit'] as String),
        spentMinor = parseMinor(j['spent'] as String),
        remainingMinor = parseMinor(j['remaining'] as String),
        percentUsed = _num(j['percentUsed']),
        exceeded = j['exceeded'] == true;

  final String budgetId;
  final String? categoryId, category;
  final int limitMinor, spentMinor, remainingMinor;
  final double percentUsed;
  final bool exceeded;

  bool get isOverall => categoryId == null;
}

class BudgetWarning {
  BudgetWarning.fromJson(Json j)
      : category = j['category'] as String?,
        percentUsed = _num(j['percentUsed']),
        exceeded = j['exceeded'] == true;

  final String? category;
  final double percentUsed;
  final bool exceeded;

  String get message {
    final label = category ?? 'Monthly';
    final pct = percentUsed.round();
    return exceeded ? '$label budget exceeded ($pct%)' : '$label budget $pct% used';
  }
}

/// What POST /expenses/scan read off a slip. A null field means the model couldn't read it.
class SlipDraft {
  const SlipDraft({this.amountMinor, this.categoryId, this.method, this.date, this.note});

  SlipDraft.fromJson(Json j)
      : amountMinor = j['amount'] == null ? null : parseMinor(j['amount'] as String),
        categoryId = j['categoryId'] as String?,
        method = j['paymentMethod'] == null ? null : PaymentMethod.fromApi(j['paymentMethod'] as String),
        date = j['spentAt'] == null ? null : _date(j['spentAt']),
        note = j['description'] as String?;

  final int? amountMinor;
  final String? categoryId;
  final PaymentMethod? method;
  final DateTime? date;
  final String? note;
}

typedef Breakdown = ({String label, int totalMinor, int count});

class MonthlyReport {
  MonthlyReport.fromJson(Json j)
      : totalIncomeMinor = parseMinor(j['totalIncome'] as String),
        totalExpenseMinor = parseMinor(j['totalExpense'] as String),
        netMinor = parseMinor(j['net'] as String),
        expenseCount = j['expenseCount'] as int,
        byCategory = [
          for (final c in j['byCategory'] as List)
            (label: c['category'] as String, totalMinor: parseMinor(c['total'] as String), count: c['count'] as int),
        ],
        byPaymentMethod = [
          for (final p in j['byPaymentMethod'] as List)
            (
              label: PaymentMethod.fromApi(p['paymentMethod'] as String?).label,
              totalMinor: parseMinor(p['total'] as String),
              count: p['count'] as int,
            ),
        ],
        byDay = [
          for (final d in j['byDay'] as List) (date: _date(d['date']), totalMinor: parseMinor(d['total'] as String)),
        ];

  final int totalIncomeMinor, totalExpenseMinor, netMinor, expenseCount;
  final List<Breakdown> byCategory, byPaymentMethod;
  final List<({DateTime date, int totalMinor})> byDay;
}
