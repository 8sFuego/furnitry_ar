import 'dart:io';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as path;

class StorageService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Upload image to Supabase Storage
  Future<String> uploadImage({
    required File imageFile,
    required String bucketName,
    String? folder,
  }) async {
    try {
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${path.basename(imageFile.path)}';
      final filePath = folder != null ? '$folder/$fileName' : fileName;

      // Read file bytes
      final fileBytes = await imageFile.readAsBytes();

      // Upload to Supabase Storage
      await _supabase.storage.from(bucketName).uploadBinary(
            filePath,
            fileBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: false,
            ),
          );

      // Get public URL
      final publicUrl = _supabase.storage.from(bucketName).getPublicUrl(filePath);

      return publicUrl;
    } catch (e) {
      rethrow;
    }
  }

  // Upload payment proof image
  Future<String> uploadPaymentProof(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'payment-proofs',
      folder: 'proofs',
    );
  }

  Future<String> uploadDeliveryProof({
    required File imageFile,
    required String orderId,
  }) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'delivery-proofs',
      folder: 'orders/$orderId',
    );
  }

  // Upload material image
  Future<String> uploadMaterialImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'materials',
      folder: 'images',
    );
  }

  // Upload material image from bytes (for web)
  Future<String> uploadMaterialImageBytes(Uint8List bytes, String filePath) async {
    await _supabase.storage.from('materials').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    
    // Get public URL
    final publicUrl = _supabase.storage.from('materials').getPublicUrl(filePath);
    return publicUrl;
  }

  // Upload image from bytes (generic, for web)
  Future<String> uploadImageBytes({
    required Uint8List bytes,
    required String bucketName,
    required String filePath,
  }) async {
    try {
      await _supabase.storage.from(bucketName).uploadBinary(
            filePath,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: false,
            ),
          );
      
      // Get public URL
      final publicUrl = _supabase.storage.from(bucketName).getPublicUrl(filePath);
      return publicUrl;
    } catch (e) {
      rethrow;
    }
  }

  // Upload finish image
  Future<String> uploadFinishImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'finishes',
      folder: 'images',
    );
  }

  // Upload finish image from bytes (for web)
  Future<String> uploadFinishImageBytes(Uint8List bytes, String filePath) async {
    await _supabase.storage.from('finishes').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    
    // Get public URL
    final publicUrl = _supabase.storage.from('finishes').getPublicUrl(filePath);
    return publicUrl;
  }

  // Upload fabric image
  Future<String> uploadFabricImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'fabrics',
      folder: 'images',
    );
  }

  // Upload fabric image from bytes (for web)
  Future<String> uploadFabricImageBytes(Uint8List bytes, String filePath) async {
    await _supabase.storage.from('fabrics').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    
    // Get public URL
    final publicUrl = _supabase.storage.from('fabrics').getPublicUrl(filePath);
    return publicUrl;
  }

  // Upload add-on image
  Future<String> uploadAddOnImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'add_ons',
      folder: 'images',
    );
  }

  // Upload add-on image from bytes (for web)
  Future<String> uploadAddOnImageBytes(Uint8List bytes, String filePath) async {
    await _supabase.storage.from('add_ons').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    
    // Get public URL
    final publicUrl = _supabase.storage.from('add_ons').getPublicUrl(filePath);
    return publicUrl;
  }

  // Upload furniture image
  Future<String> uploadFurnitureImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'furniture',
      folder: 'images',
    );
  }

  // Upload furniture image from bytes (for web)
  Future<String> uploadFurnitureImageBytes(Uint8List bytes, String filePath) async {
    await _supabase.storage.from('furniture').uploadBinary(
          filePath,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    
    // Get public URL
    final publicUrl = _supabase.storage.from('furniture').getPublicUrl(filePath);
    return publicUrl;
  }

  // Upload 3D model file (GLB/GLTF)
  Future<String> upload3DModel({
    required File modelFile,
    required String fileName,
  }) async {
    try {
      final filePath = 'models/$fileName';
      
      // Read file bytes
      final fileBytes = await modelFile.readAsBytes();
      
      // Determine content type based on file extension
      final extension = path.extension(fileName).toLowerCase();
      String contentType;
      if (extension == '.glb') {
        contentType = 'model/gltf-binary';
      } else if (extension == '.gltf') {
        contentType = 'application/json'; // GLTF is JSON
      } else {
        contentType = 'application/octet-stream';
      }

      // Upload to Supabase Storage
      await _supabase.storage.from('furniture').uploadBinary(
            filePath,
            fileBytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: false,
            ),
          );

      // Get public URL
      final publicUrl = _supabase.storage.from('furniture').getPublicUrl(filePath);

      return publicUrl;
    } catch (e) {
      rethrow;
    }
  }

  // Upload 3D model from bytes (for web)
  Future<String> upload3DModelBytes({
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final filePath = 'models/$fileName';
      
      // Determine content type based on file extension
      final extension = path.extension(fileName).toLowerCase();
      String contentType;
      if (extension == '.glb') {
        contentType = 'model/gltf-binary';
      } else if (extension == '.gltf') {
        contentType = 'application/json';
      } else {
        contentType = 'application/octet-stream';
      }

      // Upload to Supabase Storage
      await _supabase.storage.from('furniture').uploadBinary(
            filePath,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: false,
            ),
          );

      // Get public URL
      final publicUrl = _supabase.storage.from('furniture').getPublicUrl(filePath);

      return publicUrl;
    } catch (e) {
      rethrow;
    }
  }

  // Upload custom design model (file)
  Future<String> uploadCustomDesignModel({
    required File modelFile,
    required String designId,
    String? fileName,
  }) async {
    final normalizedFileName = fileName ?? '${DateTime.now().millisecondsSinceEpoch}_model.glb';
    final filePath = 'designs/$designId/$normalizedFileName';
    final fileBytes = await modelFile.readAsBytes();
    return _uploadCustomDesignModelBytes(bytes: fileBytes, filePath: filePath);
  }

  // Upload custom design model from bytes (web)
  Future<String> uploadCustomDesignModelBytes({
    required Uint8List bytes,
    required String designId,
    String? fileName,
  }) async {
    final normalizedFileName = fileName ?? '${DateTime.now().millisecondsSinceEpoch}_model.glb';
    final filePath = 'designs/$designId/$normalizedFileName';
    return _uploadCustomDesignModelBytes(bytes: bytes, filePath: filePath);
  }

  Future<String> _uploadCustomDesignModelBytes({
    required Uint8List bytes,
    required String filePath,
  }) async {
    try {
      // Determine content type from extension
      final extension = path.extension(filePath).toLowerCase();
      String contentType;
      if (extension == '.glb') {
        contentType = 'model/gltf-binary';
      } else if (extension == '.gltf') {
        contentType = 'model/gltf+json';
      } else {
        contentType = 'application/octet-stream';
      }

      await _supabase.storage.from('custom-design-models').uploadBinary(
            filePath,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true,
            ),
          );

      return _supabase.storage.from('custom-design-models').getPublicUrl(filePath);
    } catch (e) {
      rethrow;
    }
  }

  // Upload warranty claim image
  Future<String> uploadWarrantyClaimImage(File imageFile) async {
    return uploadImage(
      imageFile: imageFile,
      bucketName: 'warranty-claims',
      folder: 'images',
    );
  }

  // Delete image from storage
  Future<void> deleteImage({
    required String bucketName,
    required String filePath,
  }) async {
    try {
      await _supabase.storage.from(bucketName).remove([filePath]);
    } catch (e) {
      rethrow;
    }
  }
}

