class DateFormatter {
  DateFormatter._();

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String date(DateTime? d) {
    if (d == null) return '-';
    final l = d.toLocal();
    return '${l.year}-${_two(l.month)}-${_two(l.day)}';
  }

  static String dateTime(DateTime? d) {
    if (d == null) return 'Pending…';
    final l = d.toLocal();
    return '${date(l)} ${_two(l.hour)}:${_two(l.minute)}';
  }
}
