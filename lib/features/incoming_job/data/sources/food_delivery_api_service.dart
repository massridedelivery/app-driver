import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:massdrive/core/constants/endpoints.dart';

abstract class FoodDeliveryApiService {
  Future<Response> acceptOrder(String orderId);
  Future<Response> rejectOrder(String orderId);
  Future<Response> pickedUpOrder(String orderId);

  /// [proofPhoto]: the file key of the photo of the food at the door.
  Future<Response> deliveredOrder(String orderId, {String? proofPhoto});

  /// The customer isn't at the door: opens the office's wait. Sending it
  /// again starts the wait over.
  Future<Response> reportNoShow(String orderId);

  /// Close the order as not delivered, once the wait is over.
  Future<Response> failedOrder(String orderId, {String? proofPhoto});

  /// Give the order back before the pick-up; it goes to another rider.
  Future<Response> giveBackOrder(String orderId, String reason);
  Future<Response<List<dynamic>>> getActiveOrders();
}

@LazySingleton(as: FoodDeliveryApiService)
class FoodDeliveryApiServiceImpl implements FoodDeliveryApiService {
  final Dio _dio;

  FoodDeliveryApiServiceImpl(this._dio);

  @override
  Future<Response> acceptOrder(String orderId) async {
    final endpoint = Endpoints.foodDriverOrdersAccept.replaceAll(
      ':id',
      orderId,
    );
    return await _dio.post(endpoint);
  }

  @override
  Future<Response> rejectOrder(String orderId) async {
    final endpoint = Endpoints.foodDriverOrdersReject.replaceAll(
      ':id',
      orderId,
    );
    return await _dio.post(endpoint);
  }

  @override
  Future<Response> pickedUpOrder(String orderId) async {
    final endpoint = Endpoints.foodDriverOrdersPickedUp.replaceAll(
      ':id',
      orderId,
    );
    return await _dio.post(endpoint);
  }

  @override
  Future<Response> deliveredOrder(String orderId, {String? proofPhoto}) =>
      _dio.post(
        Endpoints.foodDriverOrdersDelivered.replaceAll(':id', orderId),
        data: _proof(proofPhoto),
      );

  @override
  Future<Response> reportNoShow(String orderId) =>
      _dio.post(Endpoints.foodDriverOrdersNoShow.replaceAll(':id', orderId));

  @override
  Future<Response> failedOrder(String orderId, {String? proofPhoto}) =>
      _dio.post(
        Endpoints.foodDriverOrdersFailed.replaceAll(':id', orderId),
        data: _proof(proofPhoto),
      );

  /// No body at all without a photo, as before there were any.
  static Map<String, String>? _proof(String? fileKey) =>
      fileKey == null ? null : {'proof_photo': fileKey};

  @override
  Future<Response> giveBackOrder(String orderId, String reason) => _dio.post(
    Endpoints.foodDriverOrdersCancel.replaceAll(':id', orderId),
    data: {'reason': reason},
  );

  @override
  Future<Response<List<dynamic>>> getActiveOrders() async {
    return await _dio.get<List<dynamic>>(Endpoints.foodDriverOrdersActive);
  }
}
