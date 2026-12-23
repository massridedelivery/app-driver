import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:massdrive/core/constants/media_category.dart';
import 'package:massdrive/core/data/sources/media_uploader.dart';
import 'package:massdrive/features/chat/domain/chat_image_processing.dart';
import 'package:massdrive/features/dependency_injection.dart';

/// Opens the camera and returns the picture ready to upload: at most
/// 1600 px, JPEG, no EXIF (phone photos carry GPS). Null when closed without
/// a picture; throws when the camera can't be opened.
final foodProofCameraProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: chatImageMaxSide.toDouble(),
      maxHeight: chatImageMaxSide.toDouble(),
      imageQuality: 95,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    return compute(prepareChatImage, await picked.readAsBytes());
  },
);

/// The driver is standing at a door: past this, offer to go on without it.
const foodProofUploadLimit = Duration(seconds: 40);

/// Uploads a delivery photo and returns its file key.
final foodProofUploadProvider = Provider<Future<String> Function(Uint8List)>(
  (ref) =>
      (jpeg) => MediaUploader(
        ref.read(dioProvider),
        MediaCategory.deliveryProof,
      ).upload(jpeg).timeout(foodProofUploadLimit),
);
