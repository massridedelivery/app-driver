import 'package:dio/dio.dart';
import 'package:massdrive/core/constants/media_category.dart';
import 'package:massdrive/core/data/sources/media_uploader.dart';

/// Uploads a profile photo to the public `avatar` category and returns its
/// file_key, for `PUT /api/driver/profile {"avatar_url": <file_key>}`.
///
/// The profile photo is not the sign-up selfie: that is a verification
/// document (POST /api/driver/documents, type selfie) an admin reviews and
/// keeps on record. Changing the photo goes through here and needs no review.
class ProfilePhotoUploader extends MediaUploader {
  ProfilePhotoUploader(Dio dio) : super(dio, MediaCategory.avatar);
}
