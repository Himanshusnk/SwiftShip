sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

final class ConfigurationException extends AppException {
  const ConfigurationException(super.message, {super.cause});
}

final class DataAccessException extends AppException {
  const DataAccessException(super.message, {super.cause});
}

final class AppAuthException extends AppException {
  const AppAuthException(super.message, {super.cause});
}
