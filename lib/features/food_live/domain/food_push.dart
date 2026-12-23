import 'package:massdrive/core/constants/app_routes.dart';

/// Pushes about a food order the driver holds: the back office gave it to
/// them (BE v1.6.32), or the restaurant has the food ready. Both carry
/// `order_id` and a route `/food-live/<order_id>`, which isn't an app route.
const _foodLivePushTypes = {'driver_assigned', 'order_ready'};

/// The order a tapped push opens, or null for any other push.
String? foodOrderIdFromPush(Map<String, dynamic> data) {
  if (!_foodLivePushTypes.contains(data['type']?.toString())) return null;
  final id = data['order_id']?.toString();
  if (id != null && id.isNotEmpty) return id;
  return foodOrderIdFromRoute(data['route']?.toString());
}

/// The order in a `/food-live/<order_id>` route (also the payload of the
/// notification the app draws itself), or null.
String? foodOrderIdFromRoute(String? route) {
  final segments = Uri.tryParse(route ?? '')?.pathSegments ?? const [];
  return segments.length == 2 &&
          '/${segments.first}' == AppRoutes.foodLiveNamedPage &&
          segments.last.isNotEmpty
      ? segments.last
      : null;
}

String foodLivePayload(String orderId) =>
    '${AppRoutes.foodLiveNamedPage}/$orderId';
