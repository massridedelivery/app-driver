import 'package:freezed_annotation/freezed_annotation.dart';

part 'driver_profile_entity.freezed.dart';
part 'driver_profile_entity.g.dart';

// ignore_for_file: invalid_annotation_target
@freezed
sealed class DriverProfileEntity with _$DriverProfileEntity {
  const factory DriverProfileEntity({
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'full_name') required String fullName,
    // Step-1 identity fields. The backend composes full_name from these; read
    // them directly instead of splitting full_name in the app. Null for drivers
    // who haven't filled Step 1 yet.
    @JsonKey(name: 'first_name') String? firstName,
    @JsonKey(name: 'last_name') String? lastName,
    @JsonKey(name: 'date_of_birth') String? dateOfBirth,
    String? phone,
    String? email,
    // Public URL of the profile photo (the backend turns its stored file key
    // into a full URL). Omitted when the driver has none yet.
    @JsonKey(name: 'avatar_url') String? avatarUrl,
    @Default(0.0) double rating,
    @JsonKey(name: 'total_trips') @Default(0) int totalTrips,
    @JsonKey(name: 'is_verified') @Default(false) bool isVerified,
    @Default([]) List<DocumentEntity> documents,
    @JsonKey(name: 'vehicle_type_ids') @Default([]) List<String> vehicleTypeIds,
    @JsonKey(name: 'vehicle_types')
    @Default([])
    List<VehicleTypeEntity> vehicleTypes,
    @JsonKey(name: 'vehicle_plate') String? vehiclePlate,
    @JsonKey(name: 'vehicle_color') String? vehicleColor,
    @JsonKey(name: 'vehicle_model') String? vehicleModel,
    @JsonKey(name: 'vehicle_year') int? vehicleYear,
    @JsonKey(name: 'vehicle_province') String? vehicleProvince,
    // The kind of work signed up for (FOOD | RIDE | BOTH); null until chosen.
    @JsonKey(name: 'kyc_tier') String? kycTier,
    // Who to call if something happens to the driver; null when not given.
    // Phone is E.164 (+66…).
    @JsonKey(name: 'emergency_contact')
    EmergencyContactEntity? emergencyContact,
    @Default(0.0) double balance,
    @JsonKey(name: 'commission_rate') @Default(0.0) double commissionRate,
    @JsonKey(name: 'incentive_tier') String? incentiveTier,
    @JsonKey(name: 'loyalty_points') @Default(0) int loyaltyPoints,
    @JsonKey(name: 'acceptance_rate') @Default(0.0) double acceptanceRate,
    @JsonKey(name: 'cancellation_rate') @Default(0.0) double cancellationRate,
    @JsonKey(name: 'weekly_completed_jobs') @Default(0) int weeklyCompletedJobs,
    @Default('offline') String status,
  }) = _DriverProfileEntity;

  factory DriverProfileEntity.fromJson(Map<String, dynamic> json) =>
      _$DriverProfileEntityFromJson(json);
}

extension DriverProfilePhoto on DriverProfileEntity {
  /// The profile photo to show: `avatar_url` (a full URL), the photo
  /// customers see; null (→ placeholder) when there's none. Never a selfie or
  /// other document: the sign-up selfie is a verification record, not the
  /// profile photo (backend v1.6.15).
  String? get photoUrl {
    final avatar = avatarUrl?.trim();
    if (avatar != null && avatar.startsWith('http')) return avatar;
    return null;
  }
}

/// GET /api/driver/profile `emergency_contact`: `{name, phone, relationship}`.
/// `relationship` is left out when not given.
@freezed
sealed class EmergencyContactEntity with _$EmergencyContactEntity {
  const factory EmergencyContactEntity({
    @Default('') String name,
    @Default('') String phone,
    @Default('') String relationship,
  }) = _EmergencyContactEntity;

  factory EmergencyContactEntity.fromJson(Map<String, dynamic> json) =>
      _$EmergencyContactEntityFromJson(json);
}

extension DriverEmergencyContact on DriverProfileEntity {
  /// The emergency contact on file, or null when there's none (a blank phone
  /// means cleared).
  EmergencyContactEntity? get savedEmergencyContact {
    final c = emergencyContact;
    if (c == null || c.phone.trim().isEmpty) return null;
    return c;
  }
}

@freezed
sealed class DocumentEntity with _$DocumentEntity {
  const factory DocumentEntity({
    required String type,
    required String status,
    @JsonKey(name: 'media_url') String? mediaUrl,
    @JsonKey(name: 'reviewed_at') String? reviewedAt,
    @JsonKey(name: 'rejection_reason') String? rejectionReason,
  }) = _DocumentEntity;

  factory DocumentEntity.fromJson(Map<String, dynamic> json) =>
      _$DocumentEntityFromJson(json);
}

@freezed
sealed class VehicleTypeEntity with _$VehicleTypeEntity {
  const factory VehicleTypeEntity({
    required String id,
    required String name,
    @JsonKey(name: 'display_name') required String displayName,
    String? description,
    @JsonKey(name: 'vehicle_class') String? vehicleClass,
    @JsonKey(name: 'base_fare') @Default(0.0) double baseFare,
    @JsonKey(name: 'price_per_km') @Default(0.0) double pricePerKm,
    @JsonKey(name: 'price_per_min') @Default(0.0) double pricePerMin,
    @JsonKey(name: 'min_fare') @Default(0.0) double minFare,
    @JsonKey(name: 'is_active') @Default(false) bool isActive,
    @JsonKey(name: 'created_at') String? createdAt,
    @JsonKey(name: 'updated_at') String? updatedAt,
    @JsonKey(name: 'is_enabled') @Default(false) bool isEnabled,
  }) = _VehicleTypeEntity;

  factory VehicleTypeEntity.fromJson(Map<String, dynamic> json) =>
      _$VehicleTypeEntityFromJson(json);
}
