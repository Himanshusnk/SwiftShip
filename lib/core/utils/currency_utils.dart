import 'package:intl/intl.dart';

abstract final class CurrencyUtils {
  /// Presentation formatting only. Financial values must come from PostgreSQL.
  static String format(num value, String currencyCode) =>
      NumberFormat.simpleCurrency(name: currencyCode).format(value);
}
