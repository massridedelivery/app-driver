import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:massdrive/core/constants/endpoints.dart';
import 'package:massdrive/core/constants/media_category.dart';

/// Uploads a JPEG to [category] — mint a URL, PUT the bytes to storage,
/// confirm — and returns its file_key, for the API that uses the picture.
class MediaUploader {
  MediaUploader(this._dio, this.category);

  final Dio _dio;
  final MediaCategory category;

  /// The client for the presigned storage PUT (no auth, no base URL). Tests
  /// swap it to keep the upload off the network.
  @visibleForTesting
  Dio Function() newStorageDio = () => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 120),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

  /// [jpeg] is already prepared (see `prepareChatImage`): JPEG, no EXIF, and
  /// within the category's size limit.
  Future<String> upload(Uint8List jpeg) async {
    const contentType = 'image/jpeg';
    final minted = await _dio.get<Map<String, dynamic>>(
      Endpoints.documentUploadUrl,
      queryParameters: {
        'category': category.purpose,
        'content_type': contentType,
      },
    );
    final uploadUrl = minted.data?['upload_url'] as String?;
    final fileKey = minted.data?['file_key'] as String?;
    if (uploadUrl == null || fileKey == null) {
      throw Exception('อัปโหลดรูปไม่สำเร็จ กรุณาลองใหม่อีกครั้ง');
    }

    // Raw bytes as the body, with the type the URL was minted for.
    await newStorageDio().put(
      uploadUrl,
      data: Stream.fromIterable([jpeg]),
      options: Options(
        contentType: contentType,
        headers: {'Content-Length': jpeg.length},
      ),
    );

    final confirmed = await _dio.post<Map<String, dynamic>>(
      Endpoints.mediaConfirm,
      data: {'file_key': fileKey},
    );
    if (confirmed.data?['confirmed'] != true) {
      throw Exception('อัปโหลดรูปไม่สำเร็จ กรุณาลองใหม่อีกครั้ง');
    }
    return fileKey;
  }
}
