import 'package:dio/dio.dart';
import 'package:massdrive/core/auth/session_trail.dart';
import 'package:massdrive/core/managers/api/logs/app_dio_logs.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// How much of an API call goes to the device log (logcat / the iOS
/// console), which anyone with a cable can read.
enum ApiLogLevel {
  /// Store and TestFlight builds: nothing.
  off,

  /// QA builds: method, path (ids masked), status and time. No bodies,
  /// headers or query.
  line,

  /// Debug builds: everything, with secrets and personal data masked.
  full;

  static ApiLogLevel of({required bool debug, required bool qaTools}) =>
      debug ? full : (qaTools ? line : off);
}

class AppDioLoggerInterceptor extends TalkerDioLogger {
  final Talker _talker;
  final ApiLogLevel level;

  AppDioLoggerInterceptor(this._talker, {required this.level})
    : super(
        talker: _talker,
        settings: const TalkerDioLoggerSettings(enabled: false),
      );

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[TalkerDioLogger.kDioLogsTimeStampKey] =
        DateTime.now().millisecondsSinceEpoch;

    super.onRequest(options, handler);

    if (level != ApiLogLevel.full) return;
    try {
      _talker.logCustom(
        AppDioRequestLog(
          options.extra['feature'] ?? options.path,
          requestOptions: options,
          settings: settings,
        ),
      );
    } catch (_) {
      //pass
    }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    super.onResponse(response, handler);

    final request = response.requestOptions;
    _log(
      request,
      result: '${response.statusCode}',
      full: () => AppDioResponseLog(
        request.extra['feature'] ?? request.path,
        settings: settings,
        response: response,
      ),
    );
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    super.onError(err, handler);

    final request = err.requestOptions;
    _log(
      request,
      result: '${err.response?.statusCode ?? err.type.name}',
      full: () => AppDioErrorLog(
        request.extra['feature'] ?? request.path,
        dioException: err,
        settings: settings,
      ),
    );
  }

  void _log(
    RequestOptions request, {
    required String result,
    required TalkerLog Function() full,
  }) {
    try {
      switch (level) {
        case ApiLogLevel.off:
          return;
        case ApiLogLevel.line:
          final sentAt = request.extra[TalkerDioLogger.kDioLogsTimeStampKey];
          final took = sentAt is int
              ? ' ${DateTime.now().millisecondsSinceEpoch - sentAt} ms'
              : '';
          _talker.info(
            '${request.method} ${maskedPath(request.path)} $result$took',
          );
        case ApiLogLevel.full:
          _talker.logCustom(full());
      }
    } catch (_) {
      //pass
    }
  }
}
