import 'dart:io';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;

class CloudinaryService {
  static const String cloudName = 'dqucwn0mc';
  static const String uploadPreset = 'machantaxi_uploads';

  late final CloudinaryPublic _cloudinary;

  CloudinaryService() {
    _cloudinary = CloudinaryPublic(cloudName, uploadPreset, cache: false);
  }

  /// Compress image file to reduce size
  Future<File> compressFile(File file) async {
    try {
      final filePath = file.absolute.path;
      final fileExtension = p.extension(filePath);

      // Create a temporary path for the compressed file
      final lastIndex = filePath.lastIndexOf(Platform.pathSeparator);
      final newPath = filePath.substring(0, lastIndex);
      final targetPath =
          '$newPath/compressed_${DateTime.now().millisecondsSinceEpoch}$fileExtension';

      // Ensure target path exists (though implementation creates file)

      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        quality: 70, // 70% quality
        minWidth: 1024, // Resize to max 1024 width
        minHeight: 1024, // Resize to max 1024 height
      );

      return result != null ? File(result.path) : file;
    } catch (e) {
      print('Compression error: $e');
      return file; // Return original if compression fails
    }
  }

  Future<String> uploadImage({
    required File file,
    required String folder,
    String? publicId,
  }) async {
    try {
      // Compress the image before uploading
      final compressedFile = await compressFile(file);

      final response = await _cloudinary.uploadFile(
        CloudinaryFile.fromFile(
          compressedFile.path,
          folder: folder,
          publicId: publicId,
          resourceType: CloudinaryResourceType.Image,
        ),
      );

      if (compressedFile.path != file.path) {
        try {
          await compressedFile.delete();
        } catch (_) {}
      }

      return response.secureUrl;
    } catch (e) {
      throw Exception('Failed to upload image to Cloudinary: $e');
    }
  }

  Future<void> deleteImage(String publicId) async {
    // Note: Deleting images requires Cloudinary API Secret which should not be stored in the mobile app.
    // Use a backend server for secure deletions.
    print('Deletion skipped: Client-side deletion requires signed requests.');
  }

  String getPublicIdFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments;

      // Find 'upload' segment and get everything after it (excluding version)
      final uploadIndex = pathSegments.indexOf('upload');
      if (uploadIndex != -1 && uploadIndex < pathSegments.length - 1) {
        // Skip version (vXXXXX) if present
        var startIndex = uploadIndex + 1;
        if (pathSegments[startIndex].startsWith('v')) {
          startIndex++;
        }

        // Join remaining segments and remove file extension
        final publicIdWithExt = pathSegments.sublist(startIndex).join('/');
        final publicId = publicIdWithExt.split('.').first;
        return publicId;
      }
    } catch (e) {
      print('Error extracting public ID from URL: $e');
    }
    return '';
  }

  /// Upload multiple images for a driver
  Future<Map<String, String>> uploadDriverPhotos({
    required String userId,
    required String driverId,
    File? driverSelfie,
    File? licenseFront,
    File? licenseBack,
    File? vehicleFront,
    File? vehicleBack,
    File? vehicleSide,
  }) async {
    final urls = <String, String>{};
    final folder = 'machantaxi/users/$userId/drivers/$driverId';

    try {
      if (driverSelfie != null) {
        urls['driverSelfieUrl'] = await uploadImage(
          file: driverSelfie,
          folder: folder,
          publicId: 'driver_selfie',
        );
      }

      if (licenseFront != null) {
        urls['licenseFrontUrl'] = await uploadImage(
          file: licenseFront,
          folder: folder,
          publicId: 'license_front',
        );
      }

      if (licenseBack != null) {
        urls['licenseBackUrl'] = await uploadImage(
          file: licenseBack,
          folder: folder,
          publicId: 'license_back',
        );
      }

      if (vehicleFront != null) {
        urls['vehicleFrontUrl'] = await uploadImage(
          file: vehicleFront,
          folder: folder,
          publicId: 'vehicle_front',
        );
      }

      if (vehicleBack != null) {
        urls['vehicleBackUrl'] = await uploadImage(
          file: vehicleBack,
          folder: folder,
          publicId: 'vehicle_back',
        );
      }

      if (vehicleSide != null) {
        urls['vehicleSideUrl'] = await uploadImage(
          file: vehicleSide,
          folder: folder,
          publicId: 'vehicle_side',
        );
      }

      return urls;
    } catch (e) {
      throw Exception('Failed to upload driver photos: $e');
    }
  }

  /// Delete all photos for a driver
  Future<void> deleteDriverPhotos({
    required String userId,
    required String driverId,
  }) async {
    final folder = 'machantaxi/users/$userId/drivers/$driverId';

    try {
      // Delete each photo
      await Future.wait([
        deleteImage('$folder/driver_selfie'),
        deleteImage('$folder/license_front'),
        deleteImage('$folder/license_back'),
        deleteImage('$folder/vehicle_front'),
        deleteImage('$folder/vehicle_back'),
        deleteImage('$folder/vehicle_side'),
      ]);
    } catch (e) {
      print('Error deleting driver photos: $e');
    }
  }
}
