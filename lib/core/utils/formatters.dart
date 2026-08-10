import 'package:intl/intl.dart';

class Fmt {
  static String currencySymbol = '\u20b1';

  static String money(double? amount) {
    return '$currencySymbol${_number(amount ?? 0)}';
  }

  static String moneyShort(double? amount) {
    final a = amount ?? 0;
    if (a >= 1000000) {
      return '$currencySymbol${(a / 1000000).toStringAsFixed(1)}M';
    }
    if (a >= 1000) return '$currencySymbol${(a / 1000).toStringAsFixed(1)}k';
    return money(a);
  }

  static String _number(double v) {
    final s = v.toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final idx = intPart.length - 1 - i;
      buf.write(intPart[idx]);
      if (i % 3 == 2 && idx != 0) buf.write(',');
    }
    final formatted = buf.toString().split('').reversed.join();
    final dec = parts[1];
    return dec == '00' ? formatted : '$formatted.$dec';
  }

  static String date(DateTime d) => DateFormat('MMM d, yyyy').format(d);

  static String dateShort(DateTime d) => DateFormat('MMM d').format(d);

  static String dateRange(DateTime start, DateTime? end) {
    if (end == null ||
        start.year == end.year &&
            start.month == end.month &&
            start.day == end.day) {
      return date(start);
    }
    return '${DateFormat('MMM d').format(start)} \u2013 ${DateFormat('MMM d, yyyy').format(end)}';
  }

  static String time(DateTime d) => DateFormat('h:mm a').format(d);

  static String timeOfDay(String? t) {
    if (t == null || t.isEmpty) return '';
    final parts = t.split(':');
    if (parts.length < 2) return t;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final d = DateTime(2000, 1, 1, h, m);
    return DateFormat('h:mm a').format(d);
  }

  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String durationSeconds(int seconds) =>
      duration(Duration(seconds: seconds));

  static String countdown(DateTime target) {
    final now = DateTime.now();
    final diff = target.difference(now);
    if (diff.isNegative) return 'Happening now';
    if (diff.inDays > 0) {
      final days = diff.inDays;
      return days == 1 ? '1 day to go' : '$days days to go';
    }
    if (diff.inHours > 0) {
      final h = diff.inHours;
      return h == 1 ? '1 hour to go' : '$h hours to go';
    }
    if (diff.inMinutes > 0) return '${diff.inMinutes} minutes to go';
    return 'Today';
  }
}
