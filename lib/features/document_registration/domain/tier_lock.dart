import 'package:dio/dio.dart';
import 'package:massdrive/core/managers/api/api_exception.dart';

/// PUT /api/driver/profile refused a different `kyc_tier` because the
/// application was sent or the driver is verified:
/// `409 {"error", "code": "tier_locked"}` (BE v1.6.30). Adding a kind of
/// work goes through เพิ่มประเภทงาน (/api/driver/work-upgrade).
bool isTierLockedError(Object e) {
  final Object? body = switch (e) {
    ApiException(:final body) => body,
    DioException(:final response) => response?.data,
    _ => null,
  };
  return body is Map && body['code']?.toString() == 'tier_locked';
}
