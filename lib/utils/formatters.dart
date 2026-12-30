import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _rmNumber = NumberFormat('#,##0.00', 'en_US');

  static const List<String> _monthsShort = [
    'Jan', 'Feb', 'Mac', 'Apr', 'Mei', 'Jun',
    'Jul', 'Ogo', 'Sep', 'Okt', 'Nov', 'Dis',
  ];

  static const List<String> _monthsFull = [
    'Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun',
    'Julai', 'Ogos', 'September', 'Oktober', 'November', 'Disember',
  ];

  static const List<String> _weekdays = [
    'Isnin', 'Selasa', 'Rabu', 'Khamis', 'Jumaat', 'Sabtu', 'Ahad',
  ];

  static String rm(double value, {bool showPlus = false}) {
    final absFormatted = _rmNumber.format(value.abs());
    if (value < 0) return '-RM $absFormatted';
    if (showPlus && value > 0) return '+RM $absFormatted';
    return 'RM $absFormatted';
  }

  static String qty(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  static String dateShort(DateTime date) {
    return '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';
  }

  static String dateFull(DateTime date) {
    final dayName = _weekdays[date.weekday - 1];
    return '$dayName, ${date.day} ${_monthsFull[date.month - 1]} ${date.year}';
  }

  static String time(DateTime date) {
    final hour24 = date.hour;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = hour24 < 12
        ? 'PG'
        : hour24 < 19
            ? 'PTG'
            : 'MLM';
    return '$hour12:$minute $period';
  }

  static String dateTime(DateTime date) {
    return '${dateShort(date)}, ${time(date)}';
  }

  static String monthKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    return '${date.year}-$m';
  }

  static String monthLabel(String yearMonth) {
    final parts = yearMonth.split('-');
    if (parts.length != 2) return yearMonth;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return yearMonth;
    }
    return '${_monthsFull[month - 1]} $year';
  }
}
