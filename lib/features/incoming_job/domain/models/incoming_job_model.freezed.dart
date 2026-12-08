// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'incoming_job_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$IncomingJobModel {

@JsonKey(name: 'id') String get jobId;@JsonKey(name: 'pickup_address') String get pickupAddress;@JsonKey(name: 'dropoff_address') String get dropoffAddress;@JsonKey(name: 'pickup_address_detail') String get pickupAddressDetail;@JsonKey(name: 'dropoff_address_detail') String get dropoffAddressDetail;@JsonKey(name: 'pickup_distance_km') double get pickupDistanceKm;@JsonKey(name: 'dropoff_distance_km') double get dropoffDistanceKm;@JsonKey(name: 'distance_km') double? get distanceKm;// A ride starting inside a venue (mall, airport): its pickup point's
// name, e.g. "ประตู 3" (BE v1.6.28); pickup_lat/lng are the point's own.
// Absent outside a venue.
@JsonKey(name: 'pickup_point_name') String? get pickupPointName;@JsonKey(name: 'pickup_lat') double get pickupLat;@JsonKey(name: 'pickup_lng') double get pickupLng;@JsonKey(name: 'dropoff_lat') double get dropoffLat;@JsonKey(name: 'dropoff_lng') double get dropoffLng;@JsonKey(name: 'encoded_polyline', readValue: readPolyline) String? get encodedPolyline;@JsonKey(name: 'fare') double get netIncome;// Amount the driver must actually COLLECT at the end (fare + tolls + waiting
// that accrued en route) — distinct from the display `fare`. Collecting
// `fare` under-charges (SCRUM-86 §6). Null until BE ships it.
@JsonKey(name: 'amount_due') double? get amountDue;// What the driver earns (BE #191): fare − this driver's commission, whole
// baht, toll included, promo NOT deducted. Null on older payloads — the
// card then shows the fare as "ค่าโดยสาร", never as รายได้สุทธิ.
@JsonKey(name: 'driver_net', readValue: readDriverNet) double? get driverNet;// This driver's commission on the job (driver_earnings.commission).
@JsonKey(name: 'commission', readValue: readDriverCommission) double? get driverCommission;// This driver's rate on the job, a fraction (driver_earnings.commission_rate).
@JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate) double? get driverCommissionRate;// A ride booked ahead with a fee: the fee's driver / platform parts
// (driver_earnings.advance_fee_share / advance_fee_commission, BE v1.6.26).
@JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare) double? get driverAdvanceFeeShare;@JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission) double? get driverAdvanceFeeCommission;// What makes up amount_due (= fare + toll + waiting − discount), shown as
// the collect screen's breakdown. From the active-job read (BE #198/#199).
@JsonKey(name: 'toll_fee') double get tollFee;// Another cost the driver paid for the passenger (parking, a gate) and
// what it was — inside amount_due, paid to the driver in full (BE #66).
@JsonKey(name: 'other_fee') double get otherFee;@JsonKey(name: 'other_fee_note') String? get otherFeeNote;@JsonKey(name: 'waiting_fee') double get waitingFee;@JsonKey(name: 'discount') double get discount;// The customer's unpaid fee from an earlier cancel (BE PR #15), already
// inside amount_due. The company's money, not the driver's — collected on
// its behalf. Absent → 0.
@JsonKey(name: 'prior_cancel_fee') double get priorCancelFee;// A ride booked ahead: the advance booking fee inside `fare` (split by
// its own share, not the commission rate; BE v1.6.26). 0 without one.
@JsonKey(name: 'advance_booking_fee') double get advanceBookingFee;// "PAID" once the customer paid by QR/card — then nothing is collected.
@JsonKey(name: 'payment_status') String? get paymentStatus;@JsonKey(name: 'payment_method') String get paymentMethod;@JsonKey(name: 'points') int get points;@JsonKey(name: 'service_type') String get serviceType;@JsonKey(name: 'passenger_name', readValue: readCustomerName) String get passengerName;@JsonKey(name: 'item_summary') String get itemSummary;@JsonKey(name: 'timeout_seconds') int get timeoutSeconds;@JsonKey(name: 'surge_multiplier') double get surgeMultiplier;@JsonKey(name: 'surge_active') bool get surgeActive;@JsonKey(name: 'is_scheduled') bool get isScheduled;@JsonKey(name: 'scheduled_at') String? get scheduledAt;// The customer's note to the driver (BE v1.6.26): plain text, up to 200
// characters; left out when there is none.
@JsonKey(name: 'note') String? get note;// Food Delivery fields
@JsonKey(name: 'restaurant_name') String? get restaurantName;@JsonKey(name: 'delivery_fee') double get deliveryFee;@JsonKey(name: 'subtotal') double get subtotal;@JsonKey(name: 'order_items') List<Map<String, dynamic>> get orderItems;
/// Create a copy of IncomingJobModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IncomingJobModelCopyWith<IncomingJobModel> get copyWith => _$IncomingJobModelCopyWithImpl<IncomingJobModel>(this as IncomingJobModel, _$identity);

  /// Serializes this IncomingJobModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is IncomingJobModel&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.pickupAddress, pickupAddress) || other.pickupAddress == pickupAddress)&&(identical(other.dropoffAddress, dropoffAddress) || other.dropoffAddress == dropoffAddress)&&(identical(other.pickupAddressDetail, pickupAddressDetail) || other.pickupAddressDetail == pickupAddressDetail)&&(identical(other.dropoffAddressDetail, dropoffAddressDetail) || other.dropoffAddressDetail == dropoffAddressDetail)&&(identical(other.pickupDistanceKm, pickupDistanceKm) || other.pickupDistanceKm == pickupDistanceKm)&&(identical(other.dropoffDistanceKm, dropoffDistanceKm) || other.dropoffDistanceKm == dropoffDistanceKm)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&(identical(other.pickupPointName, pickupPointName) || other.pickupPointName == pickupPointName)&&(identical(other.pickupLat, pickupLat) || other.pickupLat == pickupLat)&&(identical(other.pickupLng, pickupLng) || other.pickupLng == pickupLng)&&(identical(other.dropoffLat, dropoffLat) || other.dropoffLat == dropoffLat)&&(identical(other.dropoffLng, dropoffLng) || other.dropoffLng == dropoffLng)&&(identical(other.encodedPolyline, encodedPolyline) || other.encodedPolyline == encodedPolyline)&&(identical(other.netIncome, netIncome) || other.netIncome == netIncome)&&(identical(other.amountDue, amountDue) || other.amountDue == amountDue)&&(identical(other.driverNet, driverNet) || other.driverNet == driverNet)&&(identical(other.driverCommission, driverCommission) || other.driverCommission == driverCommission)&&(identical(other.driverCommissionRate, driverCommissionRate) || other.driverCommissionRate == driverCommissionRate)&&(identical(other.driverAdvanceFeeShare, driverAdvanceFeeShare) || other.driverAdvanceFeeShare == driverAdvanceFeeShare)&&(identical(other.driverAdvanceFeeCommission, driverAdvanceFeeCommission) || other.driverAdvanceFeeCommission == driverAdvanceFeeCommission)&&(identical(other.tollFee, tollFee) || other.tollFee == tollFee)&&(identical(other.otherFee, otherFee) || other.otherFee == otherFee)&&(identical(other.otherFeeNote, otherFeeNote) || other.otherFeeNote == otherFeeNote)&&(identical(other.waitingFee, waitingFee) || other.waitingFee == waitingFee)&&(identical(other.discount, discount) || other.discount == discount)&&(identical(other.priorCancelFee, priorCancelFee) || other.priorCancelFee == priorCancelFee)&&(identical(other.advanceBookingFee, advanceBookingFee) || other.advanceBookingFee == advanceBookingFee)&&(identical(other.paymentStatus, paymentStatus) || other.paymentStatus == paymentStatus)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.points, points) || other.points == points)&&(identical(other.serviceType, serviceType) || other.serviceType == serviceType)&&(identical(other.passengerName, passengerName) || other.passengerName == passengerName)&&(identical(other.itemSummary, itemSummary) || other.itemSummary == itemSummary)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds)&&(identical(other.surgeMultiplier, surgeMultiplier) || other.surgeMultiplier == surgeMultiplier)&&(identical(other.surgeActive, surgeActive) || other.surgeActive == surgeActive)&&(identical(other.isScheduled, isScheduled) || other.isScheduled == isScheduled)&&(identical(other.scheduledAt, scheduledAt) || other.scheduledAt == scheduledAt)&&(identical(other.note, note) || other.note == note)&&(identical(other.restaurantName, restaurantName) || other.restaurantName == restaurantName)&&(identical(other.deliveryFee, deliveryFee) || other.deliveryFee == deliveryFee)&&(identical(other.subtotal, subtotal) || other.subtotal == subtotal)&&const DeepCollectionEquality().equals(other.orderItems, orderItems));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,jobId,pickupAddress,dropoffAddress,pickupAddressDetail,dropoffAddressDetail,pickupDistanceKm,dropoffDistanceKm,distanceKm,pickupPointName,pickupLat,pickupLng,dropoffLat,dropoffLng,encodedPolyline,netIncome,amountDue,driverNet,driverCommission,driverCommissionRate,driverAdvanceFeeShare,driverAdvanceFeeCommission,tollFee,otherFee,otherFeeNote,waitingFee,discount,priorCancelFee,advanceBookingFee,paymentStatus,paymentMethod,points,serviceType,passengerName,itemSummary,timeoutSeconds,surgeMultiplier,surgeActive,isScheduled,scheduledAt,note,restaurantName,deliveryFee,subtotal,const DeepCollectionEquality().hash(orderItems)]);

@override
String toString() {
  return 'IncomingJobModel(jobId: $jobId, pickupAddress: $pickupAddress, dropoffAddress: $dropoffAddress, pickupAddressDetail: $pickupAddressDetail, dropoffAddressDetail: $dropoffAddressDetail, pickupDistanceKm: $pickupDistanceKm, dropoffDistanceKm: $dropoffDistanceKm, distanceKm: $distanceKm, pickupPointName: $pickupPointName, pickupLat: $pickupLat, pickupLng: $pickupLng, dropoffLat: $dropoffLat, dropoffLng: $dropoffLng, encodedPolyline: $encodedPolyline, netIncome: $netIncome, amountDue: $amountDue, driverNet: $driverNet, driverCommission: $driverCommission, driverCommissionRate: $driverCommissionRate, driverAdvanceFeeShare: $driverAdvanceFeeShare, driverAdvanceFeeCommission: $driverAdvanceFeeCommission, tollFee: $tollFee, otherFee: $otherFee, otherFeeNote: $otherFeeNote, waitingFee: $waitingFee, discount: $discount, priorCancelFee: $priorCancelFee, advanceBookingFee: $advanceBookingFee, paymentStatus: $paymentStatus, paymentMethod: $paymentMethod, points: $points, serviceType: $serviceType, passengerName: $passengerName, itemSummary: $itemSummary, timeoutSeconds: $timeoutSeconds, surgeMultiplier: $surgeMultiplier, surgeActive: $surgeActive, isScheduled: $isScheduled, scheduledAt: $scheduledAt, note: $note, restaurantName: $restaurantName, deliveryFee: $deliveryFee, subtotal: $subtotal, orderItems: $orderItems)';
}


}

/// @nodoc
abstract mixin class $IncomingJobModelCopyWith<$Res>  {
  factory $IncomingJobModelCopyWith(IncomingJobModel value, $Res Function(IncomingJobModel) _then) = _$IncomingJobModelCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'id') String jobId,@JsonKey(name: 'pickup_address') String pickupAddress,@JsonKey(name: 'dropoff_address') String dropoffAddress,@JsonKey(name: 'pickup_address_detail') String pickupAddressDetail,@JsonKey(name: 'dropoff_address_detail') String dropoffAddressDetail,@JsonKey(name: 'pickup_distance_km') double pickupDistanceKm,@JsonKey(name: 'dropoff_distance_km') double dropoffDistanceKm,@JsonKey(name: 'distance_km') double? distanceKm,@JsonKey(name: 'pickup_point_name') String? pickupPointName,@JsonKey(name: 'pickup_lat') double pickupLat,@JsonKey(name: 'pickup_lng') double pickupLng,@JsonKey(name: 'dropoff_lat') double dropoffLat,@JsonKey(name: 'dropoff_lng') double dropoffLng,@JsonKey(name: 'encoded_polyline', readValue: readPolyline) String? encodedPolyline,@JsonKey(name: 'fare') double netIncome,@JsonKey(name: 'amount_due') double? amountDue,@JsonKey(name: 'driver_net', readValue: readDriverNet) double? driverNet,@JsonKey(name: 'commission', readValue: readDriverCommission) double? driverCommission,@JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate) double? driverCommissionRate,@JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare) double? driverAdvanceFeeShare,@JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission) double? driverAdvanceFeeCommission,@JsonKey(name: 'toll_fee') double tollFee,@JsonKey(name: 'other_fee') double otherFee,@JsonKey(name: 'other_fee_note') String? otherFeeNote,@JsonKey(name: 'waiting_fee') double waitingFee,@JsonKey(name: 'discount') double discount,@JsonKey(name: 'prior_cancel_fee') double priorCancelFee,@JsonKey(name: 'advance_booking_fee') double advanceBookingFee,@JsonKey(name: 'payment_status') String? paymentStatus,@JsonKey(name: 'payment_method') String paymentMethod,@JsonKey(name: 'points') int points,@JsonKey(name: 'service_type') String serviceType,@JsonKey(name: 'passenger_name', readValue: readCustomerName) String passengerName,@JsonKey(name: 'item_summary') String itemSummary,@JsonKey(name: 'timeout_seconds') int timeoutSeconds,@JsonKey(name: 'surge_multiplier') double surgeMultiplier,@JsonKey(name: 'surge_active') bool surgeActive,@JsonKey(name: 'is_scheduled') bool isScheduled,@JsonKey(name: 'scheduled_at') String? scheduledAt,@JsonKey(name: 'note') String? note,@JsonKey(name: 'restaurant_name') String? restaurantName,@JsonKey(name: 'delivery_fee') double deliveryFee,@JsonKey(name: 'subtotal') double subtotal,@JsonKey(name: 'order_items') List<Map<String, dynamic>> orderItems
});




}
/// @nodoc
class _$IncomingJobModelCopyWithImpl<$Res>
    implements $IncomingJobModelCopyWith<$Res> {
  _$IncomingJobModelCopyWithImpl(this._self, this._then);

  final IncomingJobModel _self;
  final $Res Function(IncomingJobModel) _then;

/// Create a copy of IncomingJobModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? jobId = null,Object? pickupAddress = null,Object? dropoffAddress = null,Object? pickupAddressDetail = null,Object? dropoffAddressDetail = null,Object? pickupDistanceKm = null,Object? dropoffDistanceKm = null,Object? distanceKm = freezed,Object? pickupPointName = freezed,Object? pickupLat = null,Object? pickupLng = null,Object? dropoffLat = null,Object? dropoffLng = null,Object? encodedPolyline = freezed,Object? netIncome = null,Object? amountDue = freezed,Object? driverNet = freezed,Object? driverCommission = freezed,Object? driverCommissionRate = freezed,Object? driverAdvanceFeeShare = freezed,Object? driverAdvanceFeeCommission = freezed,Object? tollFee = null,Object? otherFee = null,Object? otherFeeNote = freezed,Object? waitingFee = null,Object? discount = null,Object? priorCancelFee = null,Object? advanceBookingFee = null,Object? paymentStatus = freezed,Object? paymentMethod = null,Object? points = null,Object? serviceType = null,Object? passengerName = null,Object? itemSummary = null,Object? timeoutSeconds = null,Object? surgeMultiplier = null,Object? surgeActive = null,Object? isScheduled = null,Object? scheduledAt = freezed,Object? note = freezed,Object? restaurantName = freezed,Object? deliveryFee = null,Object? subtotal = null,Object? orderItems = null,}) {
  return _then(_self.copyWith(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,pickupAddress: null == pickupAddress ? _self.pickupAddress : pickupAddress // ignore: cast_nullable_to_non_nullable
as String,dropoffAddress: null == dropoffAddress ? _self.dropoffAddress : dropoffAddress // ignore: cast_nullable_to_non_nullable
as String,pickupAddressDetail: null == pickupAddressDetail ? _self.pickupAddressDetail : pickupAddressDetail // ignore: cast_nullable_to_non_nullable
as String,dropoffAddressDetail: null == dropoffAddressDetail ? _self.dropoffAddressDetail : dropoffAddressDetail // ignore: cast_nullable_to_non_nullable
as String,pickupDistanceKm: null == pickupDistanceKm ? _self.pickupDistanceKm : pickupDistanceKm // ignore: cast_nullable_to_non_nullable
as double,dropoffDistanceKm: null == dropoffDistanceKm ? _self.dropoffDistanceKm : dropoffDistanceKm // ignore: cast_nullable_to_non_nullable
as double,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,pickupPointName: freezed == pickupPointName ? _self.pickupPointName : pickupPointName // ignore: cast_nullable_to_non_nullable
as String?,pickupLat: null == pickupLat ? _self.pickupLat : pickupLat // ignore: cast_nullable_to_non_nullable
as double,pickupLng: null == pickupLng ? _self.pickupLng : pickupLng // ignore: cast_nullable_to_non_nullable
as double,dropoffLat: null == dropoffLat ? _self.dropoffLat : dropoffLat // ignore: cast_nullable_to_non_nullable
as double,dropoffLng: null == dropoffLng ? _self.dropoffLng : dropoffLng // ignore: cast_nullable_to_non_nullable
as double,encodedPolyline: freezed == encodedPolyline ? _self.encodedPolyline : encodedPolyline // ignore: cast_nullable_to_non_nullable
as String?,netIncome: null == netIncome ? _self.netIncome : netIncome // ignore: cast_nullable_to_non_nullable
as double,amountDue: freezed == amountDue ? _self.amountDue : amountDue // ignore: cast_nullable_to_non_nullable
as double?,driverNet: freezed == driverNet ? _self.driverNet : driverNet // ignore: cast_nullable_to_non_nullable
as double?,driverCommission: freezed == driverCommission ? _self.driverCommission : driverCommission // ignore: cast_nullable_to_non_nullable
as double?,driverCommissionRate: freezed == driverCommissionRate ? _self.driverCommissionRate : driverCommissionRate // ignore: cast_nullable_to_non_nullable
as double?,driverAdvanceFeeShare: freezed == driverAdvanceFeeShare ? _self.driverAdvanceFeeShare : driverAdvanceFeeShare // ignore: cast_nullable_to_non_nullable
as double?,driverAdvanceFeeCommission: freezed == driverAdvanceFeeCommission ? _self.driverAdvanceFeeCommission : driverAdvanceFeeCommission // ignore: cast_nullable_to_non_nullable
as double?,tollFee: null == tollFee ? _self.tollFee : tollFee // ignore: cast_nullable_to_non_nullable
as double,otherFee: null == otherFee ? _self.otherFee : otherFee // ignore: cast_nullable_to_non_nullable
as double,otherFeeNote: freezed == otherFeeNote ? _self.otherFeeNote : otherFeeNote // ignore: cast_nullable_to_non_nullable
as String?,waitingFee: null == waitingFee ? _self.waitingFee : waitingFee // ignore: cast_nullable_to_non_nullable
as double,discount: null == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as double,priorCancelFee: null == priorCancelFee ? _self.priorCancelFee : priorCancelFee // ignore: cast_nullable_to_non_nullable
as double,advanceBookingFee: null == advanceBookingFee ? _self.advanceBookingFee : advanceBookingFee // ignore: cast_nullable_to_non_nullable
as double,paymentStatus: freezed == paymentStatus ? _self.paymentStatus : paymentStatus // ignore: cast_nullable_to_non_nullable
as String?,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,points: null == points ? _self.points : points // ignore: cast_nullable_to_non_nullable
as int,serviceType: null == serviceType ? _self.serviceType : serviceType // ignore: cast_nullable_to_non_nullable
as String,passengerName: null == passengerName ? _self.passengerName : passengerName // ignore: cast_nullable_to_non_nullable
as String,itemSummary: null == itemSummary ? _self.itemSummary : itemSummary // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,surgeMultiplier: null == surgeMultiplier ? _self.surgeMultiplier : surgeMultiplier // ignore: cast_nullable_to_non_nullable
as double,surgeActive: null == surgeActive ? _self.surgeActive : surgeActive // ignore: cast_nullable_to_non_nullable
as bool,isScheduled: null == isScheduled ? _self.isScheduled : isScheduled // ignore: cast_nullable_to_non_nullable
as bool,scheduledAt: freezed == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as String?,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,restaurantName: freezed == restaurantName ? _self.restaurantName : restaurantName // ignore: cast_nullable_to_non_nullable
as String?,deliveryFee: null == deliveryFee ? _self.deliveryFee : deliveryFee // ignore: cast_nullable_to_non_nullable
as double,subtotal: null == subtotal ? _self.subtotal : subtotal // ignore: cast_nullable_to_non_nullable
as double,orderItems: null == orderItems ? _self.orderItems : orderItems // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,
  ));
}

}


/// Adds pattern-matching-related methods to [IncomingJobModel].
extension IncomingJobModelPatterns on IncomingJobModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _IncomingJobModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _IncomingJobModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _IncomingJobModel value)  $default,){
final _that = this;
switch (_that) {
case _IncomingJobModel():
return $default(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _IncomingJobModel value)?  $default,){
final _that = this;
switch (_that) {
case _IncomingJobModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'id')  String jobId, @JsonKey(name: 'pickup_address')  String pickupAddress, @JsonKey(name: 'dropoff_address')  String dropoffAddress, @JsonKey(name: 'pickup_address_detail')  String pickupAddressDetail, @JsonKey(name: 'dropoff_address_detail')  String dropoffAddressDetail, @JsonKey(name: 'pickup_distance_km')  double pickupDistanceKm, @JsonKey(name: 'dropoff_distance_km')  double dropoffDistanceKm, @JsonKey(name: 'distance_km')  double? distanceKm, @JsonKey(name: 'pickup_point_name')  String? pickupPointName, @JsonKey(name: 'pickup_lat')  double pickupLat, @JsonKey(name: 'pickup_lng')  double pickupLng, @JsonKey(name: 'dropoff_lat')  double dropoffLat, @JsonKey(name: 'dropoff_lng')  double dropoffLng, @JsonKey(name: 'encoded_polyline', readValue: readPolyline)  String? encodedPolyline, @JsonKey(name: 'fare')  double netIncome, @JsonKey(name: 'amount_due')  double? amountDue, @JsonKey(name: 'driver_net', readValue: readDriverNet)  double? driverNet, @JsonKey(name: 'commission', readValue: readDriverCommission)  double? driverCommission, @JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate)  double? driverCommissionRate, @JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare)  double? driverAdvanceFeeShare, @JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission)  double? driverAdvanceFeeCommission, @JsonKey(name: 'toll_fee')  double tollFee, @JsonKey(name: 'other_fee')  double otherFee, @JsonKey(name: 'other_fee_note')  String? otherFeeNote, @JsonKey(name: 'waiting_fee')  double waitingFee, @JsonKey(name: 'discount')  double discount, @JsonKey(name: 'prior_cancel_fee')  double priorCancelFee, @JsonKey(name: 'advance_booking_fee')  double advanceBookingFee, @JsonKey(name: 'payment_status')  String? paymentStatus, @JsonKey(name: 'payment_method')  String paymentMethod, @JsonKey(name: 'points')  int points, @JsonKey(name: 'service_type')  String serviceType, @JsonKey(name: 'passenger_name', readValue: readCustomerName)  String passengerName, @JsonKey(name: 'item_summary')  String itemSummary, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'surge_multiplier')  double surgeMultiplier, @JsonKey(name: 'surge_active')  bool surgeActive, @JsonKey(name: 'is_scheduled')  bool isScheduled, @JsonKey(name: 'scheduled_at')  String? scheduledAt, @JsonKey(name: 'note')  String? note, @JsonKey(name: 'restaurant_name')  String? restaurantName, @JsonKey(name: 'delivery_fee')  double deliveryFee, @JsonKey(name: 'subtotal')  double subtotal, @JsonKey(name: 'order_items')  List<Map<String, dynamic>> orderItems)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _IncomingJobModel() when $default != null:
return $default(_that.jobId,_that.pickupAddress,_that.dropoffAddress,_that.pickupAddressDetail,_that.dropoffAddressDetail,_that.pickupDistanceKm,_that.dropoffDistanceKm,_that.distanceKm,_that.pickupPointName,_that.pickupLat,_that.pickupLng,_that.dropoffLat,_that.dropoffLng,_that.encodedPolyline,_that.netIncome,_that.amountDue,_that.driverNet,_that.driverCommission,_that.driverCommissionRate,_that.driverAdvanceFeeShare,_that.driverAdvanceFeeCommission,_that.tollFee,_that.otherFee,_that.otherFeeNote,_that.waitingFee,_that.discount,_that.priorCancelFee,_that.advanceBookingFee,_that.paymentStatus,_that.paymentMethod,_that.points,_that.serviceType,_that.passengerName,_that.itemSummary,_that.timeoutSeconds,_that.surgeMultiplier,_that.surgeActive,_that.isScheduled,_that.scheduledAt,_that.note,_that.restaurantName,_that.deliveryFee,_that.subtotal,_that.orderItems);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'id')  String jobId, @JsonKey(name: 'pickup_address')  String pickupAddress, @JsonKey(name: 'dropoff_address')  String dropoffAddress, @JsonKey(name: 'pickup_address_detail')  String pickupAddressDetail, @JsonKey(name: 'dropoff_address_detail')  String dropoffAddressDetail, @JsonKey(name: 'pickup_distance_km')  double pickupDistanceKm, @JsonKey(name: 'dropoff_distance_km')  double dropoffDistanceKm, @JsonKey(name: 'distance_km')  double? distanceKm, @JsonKey(name: 'pickup_point_name')  String? pickupPointName, @JsonKey(name: 'pickup_lat')  double pickupLat, @JsonKey(name: 'pickup_lng')  double pickupLng, @JsonKey(name: 'dropoff_lat')  double dropoffLat, @JsonKey(name: 'dropoff_lng')  double dropoffLng, @JsonKey(name: 'encoded_polyline', readValue: readPolyline)  String? encodedPolyline, @JsonKey(name: 'fare')  double netIncome, @JsonKey(name: 'amount_due')  double? amountDue, @JsonKey(name: 'driver_net', readValue: readDriverNet)  double? driverNet, @JsonKey(name: 'commission', readValue: readDriverCommission)  double? driverCommission, @JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate)  double? driverCommissionRate, @JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare)  double? driverAdvanceFeeShare, @JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission)  double? driverAdvanceFeeCommission, @JsonKey(name: 'toll_fee')  double tollFee, @JsonKey(name: 'other_fee')  double otherFee, @JsonKey(name: 'other_fee_note')  String? otherFeeNote, @JsonKey(name: 'waiting_fee')  double waitingFee, @JsonKey(name: 'discount')  double discount, @JsonKey(name: 'prior_cancel_fee')  double priorCancelFee, @JsonKey(name: 'advance_booking_fee')  double advanceBookingFee, @JsonKey(name: 'payment_status')  String? paymentStatus, @JsonKey(name: 'payment_method')  String paymentMethod, @JsonKey(name: 'points')  int points, @JsonKey(name: 'service_type')  String serviceType, @JsonKey(name: 'passenger_name', readValue: readCustomerName)  String passengerName, @JsonKey(name: 'item_summary')  String itemSummary, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'surge_multiplier')  double surgeMultiplier, @JsonKey(name: 'surge_active')  bool surgeActive, @JsonKey(name: 'is_scheduled')  bool isScheduled, @JsonKey(name: 'scheduled_at')  String? scheduledAt, @JsonKey(name: 'note')  String? note, @JsonKey(name: 'restaurant_name')  String? restaurantName, @JsonKey(name: 'delivery_fee')  double deliveryFee, @JsonKey(name: 'subtotal')  double subtotal, @JsonKey(name: 'order_items')  List<Map<String, dynamic>> orderItems)  $default,) {final _that = this;
switch (_that) {
case _IncomingJobModel():
return $default(_that.jobId,_that.pickupAddress,_that.dropoffAddress,_that.pickupAddressDetail,_that.dropoffAddressDetail,_that.pickupDistanceKm,_that.dropoffDistanceKm,_that.distanceKm,_that.pickupPointName,_that.pickupLat,_that.pickupLng,_that.dropoffLat,_that.dropoffLng,_that.encodedPolyline,_that.netIncome,_that.amountDue,_that.driverNet,_that.driverCommission,_that.driverCommissionRate,_that.driverAdvanceFeeShare,_that.driverAdvanceFeeCommission,_that.tollFee,_that.otherFee,_that.otherFeeNote,_that.waitingFee,_that.discount,_that.priorCancelFee,_that.advanceBookingFee,_that.paymentStatus,_that.paymentMethod,_that.points,_that.serviceType,_that.passengerName,_that.itemSummary,_that.timeoutSeconds,_that.surgeMultiplier,_that.surgeActive,_that.isScheduled,_that.scheduledAt,_that.note,_that.restaurantName,_that.deliveryFee,_that.subtotal,_that.orderItems);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'id')  String jobId, @JsonKey(name: 'pickup_address')  String pickupAddress, @JsonKey(name: 'dropoff_address')  String dropoffAddress, @JsonKey(name: 'pickup_address_detail')  String pickupAddressDetail, @JsonKey(name: 'dropoff_address_detail')  String dropoffAddressDetail, @JsonKey(name: 'pickup_distance_km')  double pickupDistanceKm, @JsonKey(name: 'dropoff_distance_km')  double dropoffDistanceKm, @JsonKey(name: 'distance_km')  double? distanceKm, @JsonKey(name: 'pickup_point_name')  String? pickupPointName, @JsonKey(name: 'pickup_lat')  double pickupLat, @JsonKey(name: 'pickup_lng')  double pickupLng, @JsonKey(name: 'dropoff_lat')  double dropoffLat, @JsonKey(name: 'dropoff_lng')  double dropoffLng, @JsonKey(name: 'encoded_polyline', readValue: readPolyline)  String? encodedPolyline, @JsonKey(name: 'fare')  double netIncome, @JsonKey(name: 'amount_due')  double? amountDue, @JsonKey(name: 'driver_net', readValue: readDriverNet)  double? driverNet, @JsonKey(name: 'commission', readValue: readDriverCommission)  double? driverCommission, @JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate)  double? driverCommissionRate, @JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare)  double? driverAdvanceFeeShare, @JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission)  double? driverAdvanceFeeCommission, @JsonKey(name: 'toll_fee')  double tollFee, @JsonKey(name: 'other_fee')  double otherFee, @JsonKey(name: 'other_fee_note')  String? otherFeeNote, @JsonKey(name: 'waiting_fee')  double waitingFee, @JsonKey(name: 'discount')  double discount, @JsonKey(name: 'prior_cancel_fee')  double priorCancelFee, @JsonKey(name: 'advance_booking_fee')  double advanceBookingFee, @JsonKey(name: 'payment_status')  String? paymentStatus, @JsonKey(name: 'payment_method')  String paymentMethod, @JsonKey(name: 'points')  int points, @JsonKey(name: 'service_type')  String serviceType, @JsonKey(name: 'passenger_name', readValue: readCustomerName)  String passengerName, @JsonKey(name: 'item_summary')  String itemSummary, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'surge_multiplier')  double surgeMultiplier, @JsonKey(name: 'surge_active')  bool surgeActive, @JsonKey(name: 'is_scheduled')  bool isScheduled, @JsonKey(name: 'scheduled_at')  String? scheduledAt, @JsonKey(name: 'note')  String? note, @JsonKey(name: 'restaurant_name')  String? restaurantName, @JsonKey(name: 'delivery_fee')  double deliveryFee, @JsonKey(name: 'subtotal')  double subtotal, @JsonKey(name: 'order_items')  List<Map<String, dynamic>> orderItems)?  $default,) {final _that = this;
switch (_that) {
case _IncomingJobModel() when $default != null:
return $default(_that.jobId,_that.pickupAddress,_that.dropoffAddress,_that.pickupAddressDetail,_that.dropoffAddressDetail,_that.pickupDistanceKm,_that.dropoffDistanceKm,_that.distanceKm,_that.pickupPointName,_that.pickupLat,_that.pickupLng,_that.dropoffLat,_that.dropoffLng,_that.encodedPolyline,_that.netIncome,_that.amountDue,_that.driverNet,_that.driverCommission,_that.driverCommissionRate,_that.driverAdvanceFeeShare,_that.driverAdvanceFeeCommission,_that.tollFee,_that.otherFee,_that.otherFeeNote,_that.waitingFee,_that.discount,_that.priorCancelFee,_that.advanceBookingFee,_that.paymentStatus,_that.paymentMethod,_that.points,_that.serviceType,_that.passengerName,_that.itemSummary,_that.timeoutSeconds,_that.surgeMultiplier,_that.surgeActive,_that.isScheduled,_that.scheduledAt,_that.note,_that.restaurantName,_that.deliveryFee,_that.subtotal,_that.orderItems);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _IncomingJobModel extends IncomingJobModel {
  const _IncomingJobModel({@JsonKey(name: 'id') required this.jobId, @JsonKey(name: 'pickup_address') required this.pickupAddress, @JsonKey(name: 'dropoff_address') required this.dropoffAddress, @JsonKey(name: 'pickup_address_detail') this.pickupAddressDetail = '', @JsonKey(name: 'dropoff_address_detail') this.dropoffAddressDetail = '', @JsonKey(name: 'pickup_distance_km') this.pickupDistanceKm = 0.0, @JsonKey(name: 'dropoff_distance_km') this.dropoffDistanceKm = 0.0, @JsonKey(name: 'distance_km') this.distanceKm, @JsonKey(name: 'pickup_point_name') this.pickupPointName, @JsonKey(name: 'pickup_lat') required this.pickupLat, @JsonKey(name: 'pickup_lng') required this.pickupLng, @JsonKey(name: 'dropoff_lat') required this.dropoffLat, @JsonKey(name: 'dropoff_lng') required this.dropoffLng, @JsonKey(name: 'encoded_polyline', readValue: readPolyline) this.encodedPolyline, @JsonKey(name: 'fare') required this.netIncome, @JsonKey(name: 'amount_due') this.amountDue, @JsonKey(name: 'driver_net', readValue: readDriverNet) this.driverNet, @JsonKey(name: 'commission', readValue: readDriverCommission) this.driverCommission, @JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate) this.driverCommissionRate, @JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare) this.driverAdvanceFeeShare, @JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission) this.driverAdvanceFeeCommission, @JsonKey(name: 'toll_fee') this.tollFee = 0.0, @JsonKey(name: 'other_fee') this.otherFee = 0.0, @JsonKey(name: 'other_fee_note') this.otherFeeNote, @JsonKey(name: 'waiting_fee') this.waitingFee = 0.0, @JsonKey(name: 'discount') this.discount = 0.0, @JsonKey(name: 'prior_cancel_fee') this.priorCancelFee = 0.0, @JsonKey(name: 'advance_booking_fee') this.advanceBookingFee = 0.0, @JsonKey(name: 'payment_status') this.paymentStatus, @JsonKey(name: 'payment_method') required this.paymentMethod, @JsonKey(name: 'points') this.points = 0, @JsonKey(name: 'service_type') this.serviceType = 'มอเตอร์ไซค์', @JsonKey(name: 'passenger_name', readValue: readCustomerName) this.passengerName = 'ผู้โดยสาร', @JsonKey(name: 'item_summary') this.itemSummary = '', @JsonKey(name: 'timeout_seconds') this.timeoutSeconds = 16, @JsonKey(name: 'surge_multiplier') this.surgeMultiplier = 1.0, @JsonKey(name: 'surge_active') this.surgeActive = false, @JsonKey(name: 'is_scheduled') this.isScheduled = false, @JsonKey(name: 'scheduled_at') this.scheduledAt, @JsonKey(name: 'note') this.note, @JsonKey(name: 'restaurant_name') this.restaurantName, @JsonKey(name: 'delivery_fee') this.deliveryFee = 0.0, @JsonKey(name: 'subtotal') this.subtotal = 0.0, @JsonKey(name: 'order_items') final  List<Map<String, dynamic>> orderItems = const []}): _orderItems = orderItems,super._();
  factory _IncomingJobModel.fromJson(Map<String, dynamic> json) => _$IncomingJobModelFromJson(json);

@override@JsonKey(name: 'id') final  String jobId;
@override@JsonKey(name: 'pickup_address') final  String pickupAddress;
@override@JsonKey(name: 'dropoff_address') final  String dropoffAddress;
@override@JsonKey(name: 'pickup_address_detail') final  String pickupAddressDetail;
@override@JsonKey(name: 'dropoff_address_detail') final  String dropoffAddressDetail;
@override@JsonKey(name: 'pickup_distance_km') final  double pickupDistanceKm;
@override@JsonKey(name: 'dropoff_distance_km') final  double dropoffDistanceKm;
@override@JsonKey(name: 'distance_km') final  double? distanceKm;
// A ride starting inside a venue (mall, airport): its pickup point's
// name, e.g. "ประตู 3" (BE v1.6.28); pickup_lat/lng are the point's own.
// Absent outside a venue.
@override@JsonKey(name: 'pickup_point_name') final  String? pickupPointName;
@override@JsonKey(name: 'pickup_lat') final  double pickupLat;
@override@JsonKey(name: 'pickup_lng') final  double pickupLng;
@override@JsonKey(name: 'dropoff_lat') final  double dropoffLat;
@override@JsonKey(name: 'dropoff_lng') final  double dropoffLng;
@override@JsonKey(name: 'encoded_polyline', readValue: readPolyline) final  String? encodedPolyline;
@override@JsonKey(name: 'fare') final  double netIncome;
// Amount the driver must actually COLLECT at the end (fare + tolls + waiting
// that accrued en route) — distinct from the display `fare`. Collecting
// `fare` under-charges (SCRUM-86 §6). Null until BE ships it.
@override@JsonKey(name: 'amount_due') final  double? amountDue;
// What the driver earns (BE #191): fare − this driver's commission, whole
// baht, toll included, promo NOT deducted. Null on older payloads — the
// card then shows the fare as "ค่าโดยสาร", never as รายได้สุทธิ.
@override@JsonKey(name: 'driver_net', readValue: readDriverNet) final  double? driverNet;
// This driver's commission on the job (driver_earnings.commission).
@override@JsonKey(name: 'commission', readValue: readDriverCommission) final  double? driverCommission;
// This driver's rate on the job, a fraction (driver_earnings.commission_rate).
@override@JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate) final  double? driverCommissionRate;
// A ride booked ahead with a fee: the fee's driver / platform parts
// (driver_earnings.advance_fee_share / advance_fee_commission, BE v1.6.26).
@override@JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare) final  double? driverAdvanceFeeShare;
@override@JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission) final  double? driverAdvanceFeeCommission;
// What makes up amount_due (= fare + toll + waiting − discount), shown as
// the collect screen's breakdown. From the active-job read (BE #198/#199).
@override@JsonKey(name: 'toll_fee') final  double tollFee;
// Another cost the driver paid for the passenger (parking, a gate) and
// what it was — inside amount_due, paid to the driver in full (BE #66).
@override@JsonKey(name: 'other_fee') final  double otherFee;
@override@JsonKey(name: 'other_fee_note') final  String? otherFeeNote;
@override@JsonKey(name: 'waiting_fee') final  double waitingFee;
@override@JsonKey(name: 'discount') final  double discount;
// The customer's unpaid fee from an earlier cancel (BE PR #15), already
// inside amount_due. The company's money, not the driver's — collected on
// its behalf. Absent → 0.
@override@JsonKey(name: 'prior_cancel_fee') final  double priorCancelFee;
// A ride booked ahead: the advance booking fee inside `fare` (split by
// its own share, not the commission rate; BE v1.6.26). 0 without one.
@override@JsonKey(name: 'advance_booking_fee') final  double advanceBookingFee;
// "PAID" once the customer paid by QR/card — then nothing is collected.
@override@JsonKey(name: 'payment_status') final  String? paymentStatus;
@override@JsonKey(name: 'payment_method') final  String paymentMethod;
@override@JsonKey(name: 'points') final  int points;
@override@JsonKey(name: 'service_type') final  String serviceType;
@override@JsonKey(name: 'passenger_name', readValue: readCustomerName) final  String passengerName;
@override@JsonKey(name: 'item_summary') final  String itemSummary;
@override@JsonKey(name: 'timeout_seconds') final  int timeoutSeconds;
@override@JsonKey(name: 'surge_multiplier') final  double surgeMultiplier;
@override@JsonKey(name: 'surge_active') final  bool surgeActive;
@override@JsonKey(name: 'is_scheduled') final  bool isScheduled;
@override@JsonKey(name: 'scheduled_at') final  String? scheduledAt;
// The customer's note to the driver (BE v1.6.26): plain text, up to 200
// characters; left out when there is none.
@override@JsonKey(name: 'note') final  String? note;
// Food Delivery fields
@override@JsonKey(name: 'restaurant_name') final  String? restaurantName;
@override@JsonKey(name: 'delivery_fee') final  double deliveryFee;
@override@JsonKey(name: 'subtotal') final  double subtotal;
 final  List<Map<String, dynamic>> _orderItems;
@override@JsonKey(name: 'order_items') List<Map<String, dynamic>> get orderItems {
  if (_orderItems is EqualUnmodifiableListView) return _orderItems;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_orderItems);
}


/// Create a copy of IncomingJobModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$IncomingJobModelCopyWith<_IncomingJobModel> get copyWith => __$IncomingJobModelCopyWithImpl<_IncomingJobModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$IncomingJobModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _IncomingJobModel&&(identical(other.jobId, jobId) || other.jobId == jobId)&&(identical(other.pickupAddress, pickupAddress) || other.pickupAddress == pickupAddress)&&(identical(other.dropoffAddress, dropoffAddress) || other.dropoffAddress == dropoffAddress)&&(identical(other.pickupAddressDetail, pickupAddressDetail) || other.pickupAddressDetail == pickupAddressDetail)&&(identical(other.dropoffAddressDetail, dropoffAddressDetail) || other.dropoffAddressDetail == dropoffAddressDetail)&&(identical(other.pickupDistanceKm, pickupDistanceKm) || other.pickupDistanceKm == pickupDistanceKm)&&(identical(other.dropoffDistanceKm, dropoffDistanceKm) || other.dropoffDistanceKm == dropoffDistanceKm)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&(identical(other.pickupPointName, pickupPointName) || other.pickupPointName == pickupPointName)&&(identical(other.pickupLat, pickupLat) || other.pickupLat == pickupLat)&&(identical(other.pickupLng, pickupLng) || other.pickupLng == pickupLng)&&(identical(other.dropoffLat, dropoffLat) || other.dropoffLat == dropoffLat)&&(identical(other.dropoffLng, dropoffLng) || other.dropoffLng == dropoffLng)&&(identical(other.encodedPolyline, encodedPolyline) || other.encodedPolyline == encodedPolyline)&&(identical(other.netIncome, netIncome) || other.netIncome == netIncome)&&(identical(other.amountDue, amountDue) || other.amountDue == amountDue)&&(identical(other.driverNet, driverNet) || other.driverNet == driverNet)&&(identical(other.driverCommission, driverCommission) || other.driverCommission == driverCommission)&&(identical(other.driverCommissionRate, driverCommissionRate) || other.driverCommissionRate == driverCommissionRate)&&(identical(other.driverAdvanceFeeShare, driverAdvanceFeeShare) || other.driverAdvanceFeeShare == driverAdvanceFeeShare)&&(identical(other.driverAdvanceFeeCommission, driverAdvanceFeeCommission) || other.driverAdvanceFeeCommission == driverAdvanceFeeCommission)&&(identical(other.tollFee, tollFee) || other.tollFee == tollFee)&&(identical(other.otherFee, otherFee) || other.otherFee == otherFee)&&(identical(other.otherFeeNote, otherFeeNote) || other.otherFeeNote == otherFeeNote)&&(identical(other.waitingFee, waitingFee) || other.waitingFee == waitingFee)&&(identical(other.discount, discount) || other.discount == discount)&&(identical(other.priorCancelFee, priorCancelFee) || other.priorCancelFee == priorCancelFee)&&(identical(other.advanceBookingFee, advanceBookingFee) || other.advanceBookingFee == advanceBookingFee)&&(identical(other.paymentStatus, paymentStatus) || other.paymentStatus == paymentStatus)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.points, points) || other.points == points)&&(identical(other.serviceType, serviceType) || other.serviceType == serviceType)&&(identical(other.passengerName, passengerName) || other.passengerName == passengerName)&&(identical(other.itemSummary, itemSummary) || other.itemSummary == itemSummary)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds)&&(identical(other.surgeMultiplier, surgeMultiplier) || other.surgeMultiplier == surgeMultiplier)&&(identical(other.surgeActive, surgeActive) || other.surgeActive == surgeActive)&&(identical(other.isScheduled, isScheduled) || other.isScheduled == isScheduled)&&(identical(other.scheduledAt, scheduledAt) || other.scheduledAt == scheduledAt)&&(identical(other.note, note) || other.note == note)&&(identical(other.restaurantName, restaurantName) || other.restaurantName == restaurantName)&&(identical(other.deliveryFee, deliveryFee) || other.deliveryFee == deliveryFee)&&(identical(other.subtotal, subtotal) || other.subtotal == subtotal)&&const DeepCollectionEquality().equals(other._orderItems, _orderItems));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,jobId,pickupAddress,dropoffAddress,pickupAddressDetail,dropoffAddressDetail,pickupDistanceKm,dropoffDistanceKm,distanceKm,pickupPointName,pickupLat,pickupLng,dropoffLat,dropoffLng,encodedPolyline,netIncome,amountDue,driverNet,driverCommission,driverCommissionRate,driverAdvanceFeeShare,driverAdvanceFeeCommission,tollFee,otherFee,otherFeeNote,waitingFee,discount,priorCancelFee,advanceBookingFee,paymentStatus,paymentMethod,points,serviceType,passengerName,itemSummary,timeoutSeconds,surgeMultiplier,surgeActive,isScheduled,scheduledAt,note,restaurantName,deliveryFee,subtotal,const DeepCollectionEquality().hash(_orderItems)]);

@override
String toString() {
  return 'IncomingJobModel(jobId: $jobId, pickupAddress: $pickupAddress, dropoffAddress: $dropoffAddress, pickupAddressDetail: $pickupAddressDetail, dropoffAddressDetail: $dropoffAddressDetail, pickupDistanceKm: $pickupDistanceKm, dropoffDistanceKm: $dropoffDistanceKm, distanceKm: $distanceKm, pickupPointName: $pickupPointName, pickupLat: $pickupLat, pickupLng: $pickupLng, dropoffLat: $dropoffLat, dropoffLng: $dropoffLng, encodedPolyline: $encodedPolyline, netIncome: $netIncome, amountDue: $amountDue, driverNet: $driverNet, driverCommission: $driverCommission, driverCommissionRate: $driverCommissionRate, driverAdvanceFeeShare: $driverAdvanceFeeShare, driverAdvanceFeeCommission: $driverAdvanceFeeCommission, tollFee: $tollFee, otherFee: $otherFee, otherFeeNote: $otherFeeNote, waitingFee: $waitingFee, discount: $discount, priorCancelFee: $priorCancelFee, advanceBookingFee: $advanceBookingFee, paymentStatus: $paymentStatus, paymentMethod: $paymentMethod, points: $points, serviceType: $serviceType, passengerName: $passengerName, itemSummary: $itemSummary, timeoutSeconds: $timeoutSeconds, surgeMultiplier: $surgeMultiplier, surgeActive: $surgeActive, isScheduled: $isScheduled, scheduledAt: $scheduledAt, note: $note, restaurantName: $restaurantName, deliveryFee: $deliveryFee, subtotal: $subtotal, orderItems: $orderItems)';
}


}

/// @nodoc
abstract mixin class _$IncomingJobModelCopyWith<$Res> implements $IncomingJobModelCopyWith<$Res> {
  factory _$IncomingJobModelCopyWith(_IncomingJobModel value, $Res Function(_IncomingJobModel) _then) = __$IncomingJobModelCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'id') String jobId,@JsonKey(name: 'pickup_address') String pickupAddress,@JsonKey(name: 'dropoff_address') String dropoffAddress,@JsonKey(name: 'pickup_address_detail') String pickupAddressDetail,@JsonKey(name: 'dropoff_address_detail') String dropoffAddressDetail,@JsonKey(name: 'pickup_distance_km') double pickupDistanceKm,@JsonKey(name: 'dropoff_distance_km') double dropoffDistanceKm,@JsonKey(name: 'distance_km') double? distanceKm,@JsonKey(name: 'pickup_point_name') String? pickupPointName,@JsonKey(name: 'pickup_lat') double pickupLat,@JsonKey(name: 'pickup_lng') double pickupLng,@JsonKey(name: 'dropoff_lat') double dropoffLat,@JsonKey(name: 'dropoff_lng') double dropoffLng,@JsonKey(name: 'encoded_polyline', readValue: readPolyline) String? encodedPolyline,@JsonKey(name: 'fare') double netIncome,@JsonKey(name: 'amount_due') double? amountDue,@JsonKey(name: 'driver_net', readValue: readDriverNet) double? driverNet,@JsonKey(name: 'commission', readValue: readDriverCommission) double? driverCommission,@JsonKey(name: 'commission_rate', readValue: readDriverCommissionRate) double? driverCommissionRate,@JsonKey(name: 'advance_fee_share', readValue: readDriverAdvanceFeeShare) double? driverAdvanceFeeShare,@JsonKey(name: 'advance_fee_commission', readValue: readDriverAdvanceFeeCommission) double? driverAdvanceFeeCommission,@JsonKey(name: 'toll_fee') double tollFee,@JsonKey(name: 'other_fee') double otherFee,@JsonKey(name: 'other_fee_note') String? otherFeeNote,@JsonKey(name: 'waiting_fee') double waitingFee,@JsonKey(name: 'discount') double discount,@JsonKey(name: 'prior_cancel_fee') double priorCancelFee,@JsonKey(name: 'advance_booking_fee') double advanceBookingFee,@JsonKey(name: 'payment_status') String? paymentStatus,@JsonKey(name: 'payment_method') String paymentMethod,@JsonKey(name: 'points') int points,@JsonKey(name: 'service_type') String serviceType,@JsonKey(name: 'passenger_name', readValue: readCustomerName) String passengerName,@JsonKey(name: 'item_summary') String itemSummary,@JsonKey(name: 'timeout_seconds') int timeoutSeconds,@JsonKey(name: 'surge_multiplier') double surgeMultiplier,@JsonKey(name: 'surge_active') bool surgeActive,@JsonKey(name: 'is_scheduled') bool isScheduled,@JsonKey(name: 'scheduled_at') String? scheduledAt,@JsonKey(name: 'note') String? note,@JsonKey(name: 'restaurant_name') String? restaurantName,@JsonKey(name: 'delivery_fee') double deliveryFee,@JsonKey(name: 'subtotal') double subtotal,@JsonKey(name: 'order_items') List<Map<String, dynamic>> orderItems
});




}
/// @nodoc
class __$IncomingJobModelCopyWithImpl<$Res>
    implements _$IncomingJobModelCopyWith<$Res> {
  __$IncomingJobModelCopyWithImpl(this._self, this._then);

  final _IncomingJobModel _self;
  final $Res Function(_IncomingJobModel) _then;

/// Create a copy of IncomingJobModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? jobId = null,Object? pickupAddress = null,Object? dropoffAddress = null,Object? pickupAddressDetail = null,Object? dropoffAddressDetail = null,Object? pickupDistanceKm = null,Object? dropoffDistanceKm = null,Object? distanceKm = freezed,Object? pickupPointName = freezed,Object? pickupLat = null,Object? pickupLng = null,Object? dropoffLat = null,Object? dropoffLng = null,Object? encodedPolyline = freezed,Object? netIncome = null,Object? amountDue = freezed,Object? driverNet = freezed,Object? driverCommission = freezed,Object? driverCommissionRate = freezed,Object? driverAdvanceFeeShare = freezed,Object? driverAdvanceFeeCommission = freezed,Object? tollFee = null,Object? otherFee = null,Object? otherFeeNote = freezed,Object? waitingFee = null,Object? discount = null,Object? priorCancelFee = null,Object? advanceBookingFee = null,Object? paymentStatus = freezed,Object? paymentMethod = null,Object? points = null,Object? serviceType = null,Object? passengerName = null,Object? itemSummary = null,Object? timeoutSeconds = null,Object? surgeMultiplier = null,Object? surgeActive = null,Object? isScheduled = null,Object? scheduledAt = freezed,Object? note = freezed,Object? restaurantName = freezed,Object? deliveryFee = null,Object? subtotal = null,Object? orderItems = null,}) {
  return _then(_IncomingJobModel(
jobId: null == jobId ? _self.jobId : jobId // ignore: cast_nullable_to_non_nullable
as String,pickupAddress: null == pickupAddress ? _self.pickupAddress : pickupAddress // ignore: cast_nullable_to_non_nullable
as String,dropoffAddress: null == dropoffAddress ? _self.dropoffAddress : dropoffAddress // ignore: cast_nullable_to_non_nullable
as String,pickupAddressDetail: null == pickupAddressDetail ? _self.pickupAddressDetail : pickupAddressDetail // ignore: cast_nullable_to_non_nullable
as String,dropoffAddressDetail: null == dropoffAddressDetail ? _self.dropoffAddressDetail : dropoffAddressDetail // ignore: cast_nullable_to_non_nullable
as String,pickupDistanceKm: null == pickupDistanceKm ? _self.pickupDistanceKm : pickupDistanceKm // ignore: cast_nullable_to_non_nullable
as double,dropoffDistanceKm: null == dropoffDistanceKm ? _self.dropoffDistanceKm : dropoffDistanceKm // ignore: cast_nullable_to_non_nullable
as double,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,pickupPointName: freezed == pickupPointName ? _self.pickupPointName : pickupPointName // ignore: cast_nullable_to_non_nullable
as String?,pickupLat: null == pickupLat ? _self.pickupLat : pickupLat // ignore: cast_nullable_to_non_nullable
as double,pickupLng: null == pickupLng ? _self.pickupLng : pickupLng // ignore: cast_nullable_to_non_nullable
as double,dropoffLat: null == dropoffLat ? _self.dropoffLat : dropoffLat // ignore: cast_nullable_to_non_nullable
as double,dropoffLng: null == dropoffLng ? _self.dropoffLng : dropoffLng // ignore: cast_nullable_to_non_nullable
as double,encodedPolyline: freezed == encodedPolyline ? _self.encodedPolyline : encodedPolyline // ignore: cast_nullable_to_non_nullable
as String?,netIncome: null == netIncome ? _self.netIncome : netIncome // ignore: cast_nullable_to_non_nullable
as double,amountDue: freezed == amountDue ? _self.amountDue : amountDue // ignore: cast_nullable_to_non_nullable
as double?,driverNet: freezed == driverNet ? _self.driverNet : driverNet // ignore: cast_nullable_to_non_nullable
as double?,driverCommission: freezed == driverCommission ? _self.driverCommission : driverCommission // ignore: cast_nullable_to_non_nullable
as double?,driverCommissionRate: freezed == driverCommissionRate ? _self.driverCommissionRate : driverCommissionRate // ignore: cast_nullable_to_non_nullable
as double?,driverAdvanceFeeShare: freezed == driverAdvanceFeeShare ? _self.driverAdvanceFeeShare : driverAdvanceFeeShare // ignore: cast_nullable_to_non_nullable
as double?,driverAdvanceFeeCommission: freezed == driverAdvanceFeeCommission ? _self.driverAdvanceFeeCommission : driverAdvanceFeeCommission // ignore: cast_nullable_to_non_nullable
as double?,tollFee: null == tollFee ? _self.tollFee : tollFee // ignore: cast_nullable_to_non_nullable
as double,otherFee: null == otherFee ? _self.otherFee : otherFee // ignore: cast_nullable_to_non_nullable
as double,otherFeeNote: freezed == otherFeeNote ? _self.otherFeeNote : otherFeeNote // ignore: cast_nullable_to_non_nullable
as String?,waitingFee: null == waitingFee ? _self.waitingFee : waitingFee // ignore: cast_nullable_to_non_nullable
as double,discount: null == discount ? _self.discount : discount // ignore: cast_nullable_to_non_nullable
as double,priorCancelFee: null == priorCancelFee ? _self.priorCancelFee : priorCancelFee // ignore: cast_nullable_to_non_nullable
as double,advanceBookingFee: null == advanceBookingFee ? _self.advanceBookingFee : advanceBookingFee // ignore: cast_nullable_to_non_nullable
as double,paymentStatus: freezed == paymentStatus ? _self.paymentStatus : paymentStatus // ignore: cast_nullable_to_non_nullable
as String?,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,points: null == points ? _self.points : points // ignore: cast_nullable_to_non_nullable
as int,serviceType: null == serviceType ? _self.serviceType : serviceType // ignore: cast_nullable_to_non_nullable
as String,passengerName: null == passengerName ? _self.passengerName : passengerName // ignore: cast_nullable_to_non_nullable
as String,itemSummary: null == itemSummary ? _self.itemSummary : itemSummary // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,surgeMultiplier: null == surgeMultiplier ? _self.surgeMultiplier : surgeMultiplier // ignore: cast_nullable_to_non_nullable
as double,surgeActive: null == surgeActive ? _self.surgeActive : surgeActive // ignore: cast_nullable_to_non_nullable
as bool,isScheduled: null == isScheduled ? _self.isScheduled : isScheduled // ignore: cast_nullable_to_non_nullable
as bool,scheduledAt: freezed == scheduledAt ? _self.scheduledAt : scheduledAt // ignore: cast_nullable_to_non_nullable
as String?,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,restaurantName: freezed == restaurantName ? _self.restaurantName : restaurantName // ignore: cast_nullable_to_non_nullable
as String?,deliveryFee: null == deliveryFee ? _self.deliveryFee : deliveryFee // ignore: cast_nullable_to_non_nullable
as double,subtotal: null == subtotal ? _self.subtotal : subtotal // ignore: cast_nullable_to_non_nullable
as double,orderItems: null == orderItems ? _self._orderItems : orderItems // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,
  ));
}


}

// dart format on
