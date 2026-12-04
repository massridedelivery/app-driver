import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/profile/domain/entities/driver_profile_entity.dart';

/// The back office's "สมัครงาน" stayed "ยังไม่ได้เลือก" for every driver who
/// signed up in the app: the tier picked (FOOD / RIDE / BOTH) never left the
/// phone. It is now PUT as `kyc_tier`.
class _Repo implements DocumentRegistrationRepository {
  final calls = <String>[];

  @override
  Future<void> saveKycTier(KycTier tier) async => calls.add('tier:${tier.api}');

  @override
  Future<void> submitFinalConsent(bool criminalCheckConsent) async =>
      calls.add('submit');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late _Repo repo;
  setUp(() {
    repo = _Repo();
    getIt.registerSingleton<DocumentRegistrationRepository>(repo);
  });
  tearDown(() => getIt.reset());

  test('the API values', () {
    expect(KycTier.food.api, 'FOOD');
    expect(KycTier.ride.api, 'RIDE');
    expect(KycTier.both.api, 'BOTH');
    expect(KycTier.fromApi('ride'), KycTier.ride);
    expect(KycTier.fromApi(' BOTH '), KycTier.both);
    expect(KycTier.fromApi(null), isNull);
    expect(KycTier.fromApi('TRUCK'), isNull);
  });

  test('picking a tier saves it; going back saves nothing', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // Keep the auto-dispose controller alive, as the open screen does.
    c.listen(registrationControllerProvider, (_, _) {});
    final n = c.read(registrationControllerProvider.notifier);

    n.setTier(KycTier.ride);
    await pumpEventQueue();
    expect(repo.calls, ['tier:RIDE']);

    n.setTier(null);
    n.setTier(KycTier.food);
    await pumpEventQueue();
    expect(repo.calls, ['tier:RIDE', 'tier:FOOD']);
  });

  test('the application carries the tier, sent before the submit', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.listen(registrationControllerProvider, (_, _) {});
    final n = c.read(registrationControllerProvider.notifier);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    n.state = const RegistrationState(
      selectedTier: KycTier.food,
      isProfileComplete: true,
      isProfilePhotoComplete: true,
      isIdCardComplete: true,
      isDrivingLicenseComplete: true,
      isBankAccountComplete: true,
      isVehicleInfoComplete: true,
      isVehiclePhotoComplete: true,
    );

    await n.submitApplication(true);
    expect(repo.calls.take(2), ['tier:FOOD', 'submit']);
  });

  test('the profile reads kyc_tier back', () {
    final p = DriverProfileEntity.fromJson({
      'user_id': 'd',
      'full_name': 'คนขับ',
      'kyc_tier': 'BOTH',
    });
    expect(KycTier.fromApi(p.kycTier), KycTier.both);
  });
}
