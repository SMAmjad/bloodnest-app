import 'package:intl/intl.dart';

abstract final class Fmt {
  static final _date = DateFormat('d MMM yyyy');
  static final _dateTime = DateFormat('d MMM yyyy, h:mm a');

  static String date(DateTime? d) => d == null ? '—' : _date.format(d);
  static String dateTime(DateTime? d) => d == null ? '—' : _dateTime.format(d);

  static String timeAgo(DateTime? d) {
    if (d == null) return 'Just now';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return '1 day ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return date(d);
  }

  static String km(double km) => km < 1
      ? '${(km * 1000).round()} m away'
      : '${km.toStringAsFixed(1)} km away';

  static String units(int n) => '$n unit${n == 1 ? '' : 's'}';
}
