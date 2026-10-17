// Minor-unit ints: API strings, amount input, MMK formatting.

/// "5000.00" → 500000. Accepts the API's decimal strings (≤ 2 places).
int parseMinor(String s) {
  final neg = s.startsWith('-');
  final parts = (neg ? s.substring(1) : s).split('.');
  final frac = parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';
  final v = int.parse(parts[0]) * 100 + int.parse(frac);
  return neg ? -v : v;
}

/// What the user typed → minor units, or null if it isn't a positive amount with ≤ 2 decimals.
int? parseAmountInput(String s) {
  final t = s.replaceAll(RegExp(r'[,\s]'), '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(t)) return null;
  final v = parseMinor(t);
  return v > 0 ? v : null;
}

String toApiString(int minor) {
  final a = minor.abs();
  return '${minor < 0 ? '-' : ''}${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
}

num toApiNumber(int minor) => minor % 100 == 0 ? minor ~/ 100 : minor / 100;

/// 2133300 → "21,333 MMK"; keeps cents only when non-zero.
String formatMmk(int minor) {
  final a = minor.abs();
  final whole = (a ~/ 100).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final cents = a % 100;
  final frac = cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}';
  return '${minor < 0 ? '-' : ''}$whole$frac MMK';
}

/// Remaining budget split over the days left, floored to whole MMK.
int dailyAllowanceMinor(int remainingMinor, int daysLeft) =>
    remainingMinor <= 0 ? 0 : (remainingMinor ~/ daysLeft) ~/ 100 * 100;
