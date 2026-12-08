import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/features/dependency_injection.dart';
import 'package:massdrive/features/document_registration/domain/models/registration_status.dart';
import 'package:massdrive/features/document_registration/domain/online_gate.dart';
import 'package:massdrive/features/document_registration/domain/repositories/document_registration_repository.dart';
import 'package:massdrive/features/document_registration/presentation/controllers/registration_controller.dart';
import 'package:massdrive/features/document_registration/presentation/states/registration_state.dart';
import 'package:massdrive/features/profile/domain/entities/driver_profile_entity.dart';
import 'package:massdrive/features/profile/domain/profile_updates.dart';
import 'package:massdrive/features/profile/domain/repositories/profile_repository.dart';
import 'package:massdrive/features/profile/domain/repositories/vehicle_repository.dart';
import 'package:massdrive/features/profile/presentation/controllers/profile_controller.dart';

/// The office approved FOOD → BOTH: the server now says BOTH, with the
/// passenger type enabled.
class _Server {
  bool approved = false;
  int checklistReads = 0;

  Future<ServerChecklist> fetchServerChecklist() async {
    checklistReads++;
    return ServerChecklist(
      isVerified: true,
      tier: approved ? KycTier.both : KycTier.food,
    );
  }

  Future<DriverProfileEntity> getProfile() async => DriverProfileEntity(
    userId: 'd',
    fullName: 'Driver',
    vehicleTypes: [
      const VehicleTypeEntity(
        id: 'mf',
        name: 'motorcycle_food',
        displayName: 'มอเตอร์ไซค์ส่งอาหาร',
        isEnabled: true,
      ),
      if (approved)
        const VehicleTypeEntity(
          id: 'm',
          name: 'motorcycle',
          displayName: 'มอเตอร์ไซค์รับส่งคน',
          isEnabled: true,
        ),
    ],
  );
}

class _Registration implements DocumentRegistrationRepository {
  _Registration(this.server);
  final _Server server;

  @override
  Future<ServerChecklist> fetchServerChecklist() =>
      server.fetchServerChecklist();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _Profiles implements ProfileRepository {
  _Profiles(this.server);
  final _Server server;

  @override
  Future<DriverProfileEntity> getProfile() => server.getProfile();

  @override
  Future<void> updateProfile(Map<String, dynamic> data) async {}
}

void main() {
  late _Server server;

  setUp(() {
    server = _Server();
    getIt.registerSingleton<DocumentRegistrationRepository>(
      _Registration(server),
    );
    getIt.registerSingleton<ProfileRepository>(_Profiles(server));
    getIt.registerSingleton<VehicleRepository>(_NoVehicles());
  });
  tearDown(() => getIt.reset());

  testWidgets(
    'approved work_upgrade push: profile, vehicle types and registration '
    'status are read again',
    (tester) async {
      final push = {
        'type': 'work_upgrade',
        'status': 'approved',
        'request_id': 'r1',
        'kyc_tier': 'BOTH',
      };
      expect(isWorkUpgradePush(push), isTrue);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(registrationControllerProvider, (_, _) {});
      await container.read(profileControllerProvider.notifier).fetchProfile();
      await container
          .read(registrationControllerProvider.notifier)
          .refreshServerChecklist();
      expect(
        container.read(registrationControllerProvider).server?.tier,
        KycTier.food,
      );

      server.approved = true;
      // What the push handler does on a work_upgrade push.
      ProfileUpdates.instance.notifyChanged();
      await tester.pump();

      expect(
        container.read(registrationControllerProvider).server?.tier,
        KycTier.both,
      );
      expect(
        container
            .read(profileControllerProvider)
            .profile
            ?.vehicleTypes
            .map((t) => t.name),
        ['motorcycle_food', 'motorcycle'],
      );
    },
  );

  testWidgets('registration status not read yet: the push reads nothing', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(registrationControllerProvider, (_, _) {});
    expect(
      container.read(registrationControllerProvider),
      isA<RegistrationState>(),
    );
    ProfileUpdates.instance.notifyChanged();
    await tester.pump();
    expect(server.checklistReads, 0);
  });
}

class _NoVehicles implements VehicleRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
