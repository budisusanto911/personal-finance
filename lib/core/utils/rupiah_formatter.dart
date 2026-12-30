class RupiahFormatter {
  static String format(num amount, {bool withPrefix = true}) {
    final isNegative = amount < 0;
    final rounded = amount.abs().round();
    final digits = rounded.toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write('.');
      }
    }

    final prefix = withPrefix ? 'Rp ' : '';
    return '${isNegative ? '-' : ''}$prefix${buffer.toString()}';
  }

  static String compact(num amount) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 1000000) {
      final jt = abs / 1000000;
      final formatted =
          jt == jt.roundToDouble() ? jt.toInt().toString() : jt.toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp $formatted jt';
    }
    if (abs >= 1000) {
      final rb = abs / 1000;
      final formatted =
          rb == rb.roundToDouble() ? rb.toInt().toString() : rb.toStringAsFixed(0);
      return '${sign}Rp $formatted rb';
    }
    return format(amount);
  }

  static String shortTime(DateTime dateTime) {
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String shortDate(DateTime dateTime) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dateTime.day} ${months[dateTime.month - 1]}';
  }
}
