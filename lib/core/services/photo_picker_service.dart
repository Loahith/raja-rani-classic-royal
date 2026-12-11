import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Source method chosen for picking a personal card portrait.
enum PhotoSelectionSource {
  gallery,
  camera,
}

/// Outcome returned by [PhotoPickerService.pickPhoto].
class PhotoPickResult {
  const PhotoPickResult.picked(this.bytes)
      : status = PhotoPickStatus.picked,
        errorMessage = null;

  const PhotoPickResult.cancelled()
      : bytes = null,
        status = PhotoPickStatus.cancelled,
        errorMessage = null;

  const PhotoPickResult.permissionDenied(this.errorMessage)
      : bytes = null,
        status = PhotoPickStatus.permissionDenied;

  const PhotoPickResult.error(this.errorMessage)
      : bytes = null,
        status = PhotoPickStatus.error;

  final Uint8List? bytes;
  final PhotoPickStatus status;
  final String? errorMessage;
}

enum PhotoPickStatus {
  picked,
  cancelled,
  permissionDenied,
  error,
}

/// Abstraction for device gallery and camera picking with explicit permission-denial handling.
abstract class PhotoPickerService {
  Future<PhotoPickResult> pickPhoto(PhotoSelectionSource source);
}

/// Production [PhotoPickerService] powered by `image_picker`.
class ImagePickerPhotoService implements PhotoPickerService {
  ImagePickerPhotoService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PhotoPickResult> pickPhoto(PhotoSelectionSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source == PhotoSelectionSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        // Pre-bound huge camera photos on native platforms before cropper runs.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 92,
      );
      if (file == null) {
        return const PhotoPickResult.cancelled();
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        return const PhotoPickResult.error(
          'Selected image file is empty. Please choose another photo.',
        );
      }
      return PhotoPickResult.picked(bytes);
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('camera_access_denied') ||
          code.contains('camera') && code.contains('denied')) {
        return const PhotoPickResult.permissionDenied(
          'Camera permission was denied. Please enable Camera access in device settings to take a photo, or choose one from Gallery.',
        );
      }
      if (code.contains('photo_access_denied') ||
          code.contains('access_denied') ||
          code.contains('permission')) {
        return const PhotoPickResult.permissionDenied(
          'Photo library permission was denied. Please allow photo access in settings to select an image.',
        );
      }
      return PhotoPickResult.error(
        e.message?.trim().isNotEmpty == true
            ? e.message!
            : 'Unable to open ${source == PhotoSelectionSource.camera ? 'camera' : 'gallery'}.',
      );
    } catch (_) {
      return PhotoPickResult.error(
        'Unable to access ${source == PhotoSelectionSource.camera ? 'camera' : 'photo gallery'} on this device.',
      );
    }
  }
}

/// Deterministic test implementation of [PhotoPickerService].
class FakePhotoPickerService implements PhotoPickerService {
  FakePhotoPickerService({
    this.nextGalleryResult,
    this.nextCameraResult,
  });

  PhotoPickResult? nextGalleryResult;
  PhotoPickResult? nextCameraResult;
  final List<PhotoSelectionSource> calls = [];

  @override
  Future<PhotoPickResult> pickPhoto(PhotoSelectionSource source) async {
    calls.add(source);
    if (source == PhotoSelectionSource.camera) {
      return nextCameraResult ?? const PhotoPickResult.cancelled();
    }
    return nextGalleryResult ?? const PhotoPickResult.cancelled();
  }
}
