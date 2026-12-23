import 'dart:typed_data';

import 'package:massdrive/features/food_live/domain/food_finish.dart';

/// What the driver picked when asked for a photo of the food at the door.
enum ProofChoice { photo, skip }

/// What the driver picked after the photo didn't upload.
enum ProofRetry { again, without }

/// Ends an order with a photo of the food, or without one: a photo that
/// can't be sent never keeps the driver on the job unless the backend wants
/// one (PROOF_REQUIRED). One per order and per ending; the photo is kept, so
/// a second try doesn't open the camera again.
class FoodProofFlow {
  FoodProofFlow({
    required this.ask,
    required this.take,
    required this.upload,
    required this.uploadFailed,
  });

  /// Photo or not; [kept]: one was taken on an earlier try and would be used.
  /// Null: the driver changed their mind, nothing is sent.
  final Future<ProofChoice?> Function({required bool kept}) ask;

  /// The camera's picture, ready to upload. Null when closed without one.
  final Future<Uint8List?> Function() take;

  /// Uploads it and returns the file key.
  final Future<String> Function(Uint8List jpeg) upload;

  /// [required]: ending without a photo isn't on offer. Null: changed
  /// their mind.
  final Future<ProofRetry?> Function({required bool required}) uploadFailed;

  Uint8List? _photo;
  String? _key;
  bool _required = false;

  /// [send] ends the order with a file key, or null for no photo. Null when
  /// the driver backed out before it was sent.
  Future<FoodStepResult?> run(
    Future<FoodStepResult> Function(String? key) send,
  ) async {
    var withPhoto = _required;
    if (!withPhoto) {
      final choice = await ask(kept: _photo != null);
      if (choice == null) return null;
      withPhoto = choice == ProofChoice.photo;
    }
    var refusedKeys = 0;
    while (true) {
      if (withPhoto) {
        _photo ??= await take();
        if (_photo == null) return null;
        while (_key == null) {
          try {
            _key = await upload(_photo!);
          } catch (_) {
            final next = await uploadFailed(required: _required);
            if (next == null) return null;
            if (next == ProofRetry.without) {
              withPhoto = false;
              break;
            }
          }
        }
      }
      final result = await send(withPhoto ? _key : null);
      switch (result.step) {
        case FoodStep.proofRequired:
          _required = withPhoto = true;
          _key = null;
        case FoodStep.proofInvalid when refusedKeys++ < 1:
          _key = null; // Same photo, uploaded again.
        case FoodStep.proofInvalid:
          // Twice in a row isn't a stale key: let the driver decide.
          _key = null;
          final next = await uploadFailed(required: _required);
          if (next == null) return null;
          withPhoto = next == ProofRetry.again;
        default:
          return result;
      }
    }
  }
}
