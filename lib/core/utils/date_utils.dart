import 'package:intl/intl.dart';

abstract final class DateUtilsFormatter {
  static final _date = DateFormat.yMMMd();
  static final _dateTime = DateFormat.yMMMd().add_jm();

  static String formatDate(DateTime value) => _date.format(value);
  static String formatDateTime(DateTime value) => _dateTime.format(value);
}
