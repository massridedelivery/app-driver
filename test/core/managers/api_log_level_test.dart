import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/managers/api/logs/app_dio_logger_interceptor.dart';
import 'package:talker_flutter/talker_flutter.dart';

const _phone = '0812345678';
const _nationalId = '1101700230705';
const _account = '1234567890';
const _name = 'สมชาย';
const _secrets = [_phone, _nationalId, _account, _name, 'secret-token'];

class _Backend implements HttpClientAdapter {
  int? status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (status == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'no signal',
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'phone': _phone,
        'national_id': _nationalId,
        'payout': {'account_number': _account},
        'first_name': _name,
        'status': 'ACTIVE',
      }),
      status!,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        'x-served-by': ['node-7'],
        'set-cookie': ['sid=secret-token'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Backend backend;
  late List<String> printed;

  /// One call with everything private in it; what reached the device log.
  Future<String> logOf(ApiLogLevel level, {int? status = 200}) async {
    printed = [];
    backend = _Backend()..status = status;
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = backend
      ..interceptors.add(
        AppDioLoggerInterceptor(
          Talker(logger: TalkerLogger(output: printed.add)),
          level: level,
        ),
      );
    try {
      await dio.post<Object?>(
        '/api/driver/jobs/7f0c1c3e-1f2b-4a65-9d0e-0a1b2c3d4e5f/status',
        queryParameters: {'phone': _phone, 'page': 1},
        data: {'full_name': _name, 'otp': _account, 'step': 'arrive'},
        options: Options(headers: {'Authorization': 'Bearer secret-token'}),
      );
    } on DioException {
      // Logged by the interceptor.
    }
    return printed.join('\n');
  }

  test('which build logs what', () {
    ApiLogLevel of(bool debug, bool qa) =>
        ApiLogLevel.of(debug: debug, qaTools: qa);
    expect(of(false, false), ApiLogLevel.off, reason: 'store, TestFlight');
    expect(of(false, true), ApiLogLevel.line, reason: 'the QA APK');
    expect(of(true, false), ApiLogLevel.full);
    expect(of(true, true), ApiLogLevel.full);
  });

  for (final status in [200, 422, null]) {
    final answer = status ?? 'no answer';

    test('store build, $answer: nothing at all', () async {
      expect(await logOf(ApiLogLevel.off, status: status), isEmpty);
    });

    test('QA build, $answer: one line with no data in it', () async {
      final log = await logOf(ApiLogLevel.line, status: status);
      expect(printed, hasLength(1));
      expect(log, contains('POST /api/driver/jobs/:id/status'));
      expect(log, contains('${status ?? 'connectionError'}'));
      expect(log, matches(RegExp(r'\d+ ms')));
      for (final leak in [..._secrets, 'ACTIVE', 'arrive', 'node-7', 'page']) {
        expect(log, isNot(contains(leak)));
      }
    });

    test('debug build, $answer: the data, without the private parts', () async {
      final log = await logOf(ApiLogLevel.full, status: status);
      expect(log, contains('arrive'));
      if (status != null) expect(log, contains('ACTIVE'));
      for (final leak in _secrets) {
        expect(log, isNot(contains(leak)));
        expect(log, isNot(contains(Uri.encodeQueryComponent(leak))));
      }
    });
  }
}
