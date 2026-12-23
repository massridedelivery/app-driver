import 'package:dio/dio.dart';

/// The backend refused this chat: not this driver's ride (any more), or a
/// ride booked ahead whose pre-ride contact hasn't opened
/// (`403 {"code": "CONTACT_NOT_OPEN", "contact_opens_at"}`, BE v1.6.29).
class ChatAccessDenied implements Exception {
  const ChatAccessDenied({required this.status, this.code, this.opensAt});

  final int status;
  final String? code;

  /// When chat opens, for CONTACT_NOT_OPEN.
  final DateTime? opensAt;

  bool get notOpenYet => code == 'CONTACT_NOT_OPEN';

  @override
  String toString() => 'ChatAccessDenied($status, $code)';
}

/// A 403 from the chat endpoints as [ChatAccessDenied]; null for anything
/// else (offline, 404, 5xx), which keeps the usual handling.
ChatAccessDenied? chatAccessDeniedFrom(Object e) {
  if (e is! DioException) return null;
  final status = e.response?.statusCode;
  if (status != 403) return null;
  final data = e.response?.data;
  final body = data is Map ? data : const {};
  final at = body['contact_opens_at']?.toString() ?? '';
  return ChatAccessDenied(
    status: status!,
    code: body['code']?.toString(),
    opensAt: DateTime.tryParse(at)?.toUtc(),
  );
}
