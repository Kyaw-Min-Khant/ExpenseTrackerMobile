// Month keys, date ranges, days left, labels.

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _two(int n) => n.toString().padLeft(2, '0');

String monthKey(DateTime d) => '${d.year}-${_two(d.month)}';

String dateKey(DateTime d) => '${monthKey(d)}-${_two(d.day)}';

DateTime addMonths(DateTime month, int n) => DateTime(month.year, month.month + n);

({String start, String end}) monthRange(DateTime month) => (
      start: dateKey(DateTime(month.year, month.month, 1)),
      end: dateKey(DateTime(month.year, month.month + 1, 0)),
    );

/// Days left in the month, counting today.
int daysLeftInMonth(DateTime today) =>
    DateTime(today.year, today.month + 1, 0).day - today.day + 1;

String monthLabel(DateTime d) => '${_months[d.month - 1]} ${d.year}';

String shortDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1].substring(0, 3)}';
