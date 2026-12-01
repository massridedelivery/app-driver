import 'package:dio/dio.dart';
import 'package:massdrive/core/managers/api/api_exception.dart';

/// Turns a [DioException] into an exception carrying the backend's own reason.
class ApiError {
  const ApiError._();

  /// Human-readable reason from the backend, already in the phone's language
  /// (Accept-Language): `message`, else `error`. A bare code such as
  /// `job_taken` is not a sentence and is skipped.
  static String? serverMessage(DioException e) =>
      messageFromBody(e.response?.data);

  /// [serverMessage] for a response body.
  static String? messageFromBody(Object? data) {
    if (data is! Map) return null;
    for (final key in const ['message', 'error']) {
      final text = data[key]?.toString().trim();
      if (text != null && text.isNotEmpty && !_code.hasMatch(text)) {
        return text;
      }
    }
    return null;
  }

  static final _code = RegExp(r'^[a-z0-9_.]+$');

  /// HTTP status and body of a refused request, whether it surfaced as a raw
  /// [DioException] or wrapped by `BaseApiService` as an [ApiException]
  /// (the ride endpoints). `(null, null)` for anything else.
  static ({int? status, Object? body}) httpOf(Object error) => switch (error) {
    DioException(:final response) => (
      status: response?.statusCode,
      body: response?.data,
    ),
    ApiException(:final httpStatus, :final body) => (
      status: httpStatus,
      body: body,
    ),
    _ => (status: null, body: null),
  };

  /// Rethrow with the best message available.
  static Never surface(DioException e, String fallbackMessage) {
    throw Exception(serverMessage(e) ?? fallbackMessage);
  }
}
