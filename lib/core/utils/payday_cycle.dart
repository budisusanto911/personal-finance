import 'rupiah_formatter.dart';

class PaydayPeriod {
  const PaydayPeriod({
    required this.start,
    required this.endExclusive,
  });

  final DateTime start;
  final DateTime endExclusive;

  /// Inclusive last calendar day of the period (for UI display).
  DateTime get endInclusive => endExclusive.subtract(const Duration(days: 1));

  String get label =>
      '${RupiahFormatter.shortDate(start)} – ${RupiahFormatter.shortDate(endInclusive)}';

  bool contains(DateTime dateTime) {
    return !dateTime.isBefore(start) && dateTime.isBefore(endExclusive);
  }
}

/// Calculates Indonesian payday cycles (e.g., 25 Nov – 24 Dec) deterministically.
class PaydayCycleCalculator {
  /// Returns the payday cycle shifted by [cycleOffset] (0 = current cycle, -1 = previous).
  static PaydayPeriod periodFor({
    required DateTime reference,
    required int paydayDate,
    int cycleOffset = 0,
  }) {
    final safeDay = paydayDate.clamp(1, 28);
    final refDate = DateTime(reference.year, reference.month, reference.day);

    // Base start month: if today >= paydayDate, cycle started this month; else previous month.
    var startYear = refDate.year;
    var startMonth = refDate.day >= safeDay ? refDate.month : refDate.month - 1;

    startMonth += cycleOffset;

    final start = _normalizedDate(startYear, startMonth, safeDay);
    final endExclusive = _normalizedDate(start.year, start.month + 1, safeDay);

    return PaydayPeriod(start: start, endExclusive: endExclusive);
  }

  static DateTime _normalizedDate(int year, int month, int day) {
    // Dart's DateTime handles month overflow/underflow cleanly (e.g. month 0 -> Dec prev year).
    final firstOfTarget = DateTime(year, month, 1);
    final lastDayOfMonth = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
    final clampedDay = day > lastDayOfMonth ? lastDayOfMonth : day;
    return DateTime(firstOfTarget.year, firstOfTarget.month, clampedDay);
  }
}
