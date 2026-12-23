/// Food orders as the backend sends them (BE v1.6.26), read into what the
/// app's job screens use.
library;

/// The driver's stage on a food order.
enum FoodLiveState { headingToRestaurant, atRestaurant, delivering }

/// The restaurant is still cooking: the driver already holds the order
/// (GET /api/food/driver/orders/active returns it from here on), but it
/// can't be picked up until READY_FOR_PICKUP.
const foodPreparingStatuses = {'RESTAURANT_ACCEPTED', 'PREPARING'};

/// The order ended without the driver delivering it: close its screen.
const foodEndedStatuses = {
  'CANCELLED',
  'FAILED_DELIVERY',
  'FAILED_DISPATCH',
  'EXTERNALLY_DISPATCHED',
  'RESTAURANT_REJECTED',
};

bool isRestaurantPreparing(String? status) =>
    foodPreparingStatuses.contains(status?.toUpperCase());

/// Where the live screen resumes for an order [status]: once picked up the
/// driver is on the way to the customer; before that, to the restaurant.
FoodLiveState foodLiveStateFor(String? status) =>
    status?.toUpperCase() == 'DRIVER_PICKED_UP'
    ? FoodLiveState.delivering
    : FoodLiveState.headingToRestaurant;

/// A food order (the offer frame, a WS order, or an active order) as
/// IncomingJobModel JSON. The backend names the stops after the restaurant
/// and the delivery point; ride-shaped keys, when present, win.
Map<String, dynamic> foodOrderAsJobJson(Map<String, dynamic> order) {
  final json = Map<String, dynamic>.from(order);
  double? numOf(String k) => (order[k] as num?)?.toDouble();
  String? text(String k) {
    final v = order[k]?.toString().trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  json['pickup_lat'] ??= numOf('restaurant_lat') ?? 0.0;
  json['pickup_lng'] ??= numOf('restaurant_lng') ?? 0.0;
  json['dropoff_lat'] ??= numOf('delivery_lat') ?? 0.0;
  json['dropoff_lng'] ??= numOf('delivery_lng') ?? 0.0;
  json['pickup_address'] ??=
      text('restaurant_address') ?? text('restaurant_name') ?? '';
  json['dropoff_address'] ??= text('delivery_address') ?? '';
  // The driver earns on the delivery fee, plus any part the platform waived
  // for the customer.
  json['fare'] ??=
      (numOf('delivery_fee') ?? 0) + (numOf('delivery_fee_waived') ?? 0);
  json['payment_method'] ??= '';
  json['order_items'] ??= order['items'] ?? const [];
  json['subtotal'] ??= numOf('food_total') ?? 0.0;
  json['dropoff_distance_km'] ??= numOf('fulfillment_distance_km') ?? 0.0;
  json['service_type'] ??= 'MassFood';
  return json;
}

/// The driver's current order from GET /api/food/driver/orders/active
/// (`{batch, orders: [...]}`; a bare order or a list also read), as job JSON
/// plus its status. A batch holds several: [orderId] picks one, else the
/// first. Null when there's none.
({Map<String, dynamic> json, String? status})? activeFoodOrderFrom(
  dynamic body, {
  String? orderId,
}) {
  Object? order = body;
  if (body is Map && body['orders'] is List) order = body['orders'];
  if (body is Map && body['order'] is Map) order = body['order'];
  if (order is! List) order = [order];
  order = order
      .whereType<Map>()
      .where((o) => orderId == null || o['id']?.toString() == orderId)
      .firstOrNull;
  if (order is! Map || order['id'] == null) return null;
  final map = Map<String, dynamic>.from(order);
  return (json: foodOrderAsJobJson(map), status: map['status']?.toString());
}

/// Whether the driver still holds an order, by GET .../orders/active:
/// [unknown] when the answer can't be read (offline, an unexpected body).
enum FoodHold { held, gone, unknown }

/// Reads [body] for [orderId]. A null body is the 404 "no active order"
/// (JobLiveRepository.getActiveFoodOrder).
({FoodHold hold, String? status}) foodHoldOf(Object? body, String orderId) {
  final order = activeFoodOrderFrom(body, orderId: orderId);
  if (order != null) return (hold: FoodHold.held, status: order.status);
  final readable =
      body == null || body is List || (body is Map && body['orders'] is List);
  return (hold: readable ? FoodHold.gone : FoodHold.unknown, status: null);
}

/// A food status frame about one order (`driver_assigned`, `order_ready`,
/// `status_updated`, `order_cancelled`, …): `{type, order_id, status,
/// order}`, and `reason` when the frame says why (BE v1.6.32). Null for
/// frames without an order id.
({
  String type,
  String orderId,
  String? status,
  String? reason,
  Map<String, dynamic>? order,
})?
foodFrameOf(String type, Map<String, dynamic> raw, Map<String, dynamic>? data) {
  Object? read(String k) => raw[k] ?? data?[k];
  final order = read('order');
  final orderMap = order is Map ? Map<String, dynamic>.from(order) : null;
  final id = (read('order_id') ?? orderMap?['id'])?.toString();
  if (id == null || id.isEmpty) return null;
  final status = (read('status') ?? orderMap?['status'])?.toString();
  return (
    type: type,
    orderId: id,
    status: status,
    reason: read('reason')?.toString(),
    order: orderMap,
  );
}

/// Whether a food frame ends the order for the driver: `order_cancelled`
/// (cancelled, or ended without delivery), `externally_dispatched`, or a
/// back-office `status_updated` to such a status.
bool isFoodOrderEndedFrame(String type, String? status) {
  switch (type) {
    case 'order_cancelled':
    case 'externally_dispatched':
      return true;
    case 'status_updated':
      return foodEndedStatuses.contains(status?.toUpperCase());
  }
  return false;
}

/// What the driver reads when a food order ends under them. The [reason]
/// says it best: an order the office took off the driver goes on, so its
/// [status] is a live one.
String foodOrderEndedMessage(String? status, {String? reason}) =>
    switch (reason?.toLowerCase()) {
      'reassigned' => 'ผู้ดูแลระบบมอบออเดอร์นี้ให้ไรเดอร์คนอื่นแล้ว',
      'unassigned' => 'ผู้ดูแลระบบถอนออเดอร์นี้ออกจากคุณแล้ว',
      'out_of_stock' => 'อาหารหมด ร้านยกเลิกออเดอร์นี้',
      'admin_cancelled' => 'ผู้ดูแลระบบยกเลิกออเดอร์นี้',
      _ => switch (status?.toUpperCase()) {
        'FAILED_DELIVERY' => 'ออเดอร์นี้ปิดแล้ว (ส่งไม่สำเร็จ)',
        'EXTERNALLY_DISPATCHED' => 'ออเดอร์นี้ส่งต่อให้ผู้ส่งรายอื่นแล้ว',
        'RESTAURANT_REJECTED' => 'ร้านยกเลิกออเดอร์นี้',
        _ => 'ออเดอร์นี้ถูกยกเลิกแล้ว',
      },
    };

/// The dialog title for an order that goes on without this driver, where
/// "งานถูกยกเลิก" would be wrong (the backend's push title).
const foodNotYoursTitle = 'ออเดอร์ไม่ได้เป็นของคุณแล้ว';

/// The backend no longer has the driver on the order, and nothing said why.
const foodNotYoursMessage = 'ออเดอร์นี้จบแล้ว หรือถูกมอบให้ไรเดอร์คนอื่น';

/// [foodNotYoursTitle] when the office took the order off the driver, else
/// null (the usual title).
String? foodOrderEndedTitle(String? reason) =>
    const {'reassigned', 'unassigned'}.contains(reason?.toLowerCase())
    ? foodNotYoursTitle
    : null;
