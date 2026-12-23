import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:massdrive/core/constants/media_category.dart';
import 'package:massdrive/core/data/sources/media_uploader.dart';

import 'food_harness.dart';

void main() {
  test('delivery photo: minted for delivery_proof, PUT, confirmed', () async {
    final api = FakeBackend()
      ..on('/upload-url', 200, {
        'upload_url': 'https://storage.test/k.jpg?sig=1',
        'file_key': 'delivery_proof/k.jpg',
      })
      ..on('/confirm', 200, {'confirmed': true});
    final storage = FakeBackend()..on('k.jpg?sig=1', 200);
    final uploader =
        MediaUploader(
            Dio(BaseOptions(baseUrl: 'https://api.test'))
              ..httpClientAdapter = api,
            MediaCategory.deliveryProof,
          )
          ..newStorageDio = () => Dio()..httpClientAdapter = storage;

    expect(await uploader.upload(Uint8List(3)), 'delivery_proof/k.jpg');
    expect(api.calls.first.query, {
      'category': 'delivery_proof',
      'content_type': 'image/jpeg',
    });
    expect(storage.calls, hasLength(1));
    expect(api.bodyOf('/confirm'), {'file_key': 'delivery_proof/k.jpg'});
  });
}
