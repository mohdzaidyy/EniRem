import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Source used to capture or select a photo.
enum PhotoCaptureSource { camera, gallery }

/// Raw image bytes returned by a [PhotoPicker].
class PickedPhoto {
  const PickedPhoto({
    required this.bytes,
    this.fileExtension = 'jpg',
    this.contentType = 'image/jpeg',
  });

  final Uint8List bytes;
  final String fileExtension;
  final String contentType;
}

/// Injectable picker seam so camera/gallery flows are cleanly unit-testable.
abstract interface class PhotoPicker {
  Future<PickedPhoto?> pick(PhotoCaptureSource source);
}

/// Production [PhotoPicker] backed by `package:image_picker`.
class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedPhoto?> pick(PhotoCaptureSource source) async {
    final XFile? file = await _picker.pickImage(
      source: source == PhotoCaptureSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
    );
    if (file == null) return null;

    final Uint8List bytes = await file.readAsBytes();
    final String lowerName = file.name.toLowerCase();
    final bool isPng = lowerName.endsWith('.png');
    return PickedPhoto(
      bytes: bytes,
      fileExtension: isPng ? 'png' : 'jpg',
      contentType: isPng ? 'image/png' : 'image/jpeg',
    );
  }
}
