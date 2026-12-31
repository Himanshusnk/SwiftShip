import 'app_exception.dart';

abstract final class ErrorHandler {
  static AppException from(Object error) => error is AppException
      ? error
      : DataAccessException(
          'The requested operation could not be completed.',
          cause: error,
        );
}
