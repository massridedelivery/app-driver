import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/utils/log_redaction.dart';

void main() {
  test('tokens never reach the HTTP log, at any depth', () {
    final out = redactForLog({
      'refresh_token': 'r',
      'data': {
        'access_token': 'a',
        'expires_in': 3600,
        'devices': [
          {'fcm_token': 'f', 'platform': 'ios'},
        ],
      },
      'Authorization': 'Bearer x',
    });
    expect(out, {
      'refresh_token': '*****',
      'data': {
        'access_token': '*****',
        'expires_in': 3600,
        'devices': [
          {'fcm_token': '*****', 'platform': 'ios'},
        ],
      },
      'Authorization': '*****',
    });
  });

  test('personal data is masked', () {
    for (final key in const [
      'phone',
      'recipient_phone',
      'phoneNumber',
      'national_id',
      'id_card',
      'id_number',
      'document_number',
      'driver_license',
      'licence_no',
      'vehicle_plate',
      'account_number',
      'bank_account_name',
      'bankAccountName',
      'promptpay',
      'name',
      'name_th',
      'first_name',
      'full_name',
      'customer_name',
      'display_name',
      'caller_name',
      'pickup_address',
      'dropoff_address_detail',
      'addresses',
      'date_of_birth',
      'emergency_contact',
      'email',
      'otp',
      'otp_code',
      'password',
      'Set-Cookie',
    ]) {
      expect(redactForLog({key: 'x1'}), {key: '*****'}, reason: key);
      expect(redactForLog({key: 12345}), {key: '*****'}, reason: key);
    }
  });

  test('what is needed to follow a problem stays', () {
    const data = {
      'id': 'J1',
      'status': 'ACCEPTED',
      'code': 'tier_locked',
      'message': 'ไม่พบงาน',
      'type': 'job_offer',
      'fare': 80,
      'restaurant_name': 'ข้าวมันไก่ป้าศรี',
      'bank_name': 'KBANK',
      'vehicle_type_name': 'Bike',
      'pickup_point_name': 'ประตู 3',
      'platform': 'android',
      'created_at': '2026-12-23T06:56:22Z',
    };
    expect(redactForLog(data), data);
  });

  test('a missing value and a yes/no show as sent', () {
    const data = {'phone': null, 'email': '', 'account_suspended': true};
    expect(redactForLog(data), data);
  });

  test('a personal object or list is masked whole', () {
    expect(
      redactForLog({
        'address': {'line1': '99/1'},
        'phones': ['0812345678'],
      }),
      {'address': '*****', 'phones': '*****'},
    );
  });

  test('JSON sent as text is masked too', () {
    expect(redactForLog('{"phone":"0812345678","status":"OK"}'), {
      'phone': '*****',
      'status': 'OK',
    });
    expect(redactForLog('{"phone":"08123'), '(text, 15 characters)');
  });
}
