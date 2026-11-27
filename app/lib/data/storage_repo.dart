import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase.dart';

/// Buckets are private; we store the object path and resolve a signed URL
/// on demand (see SupaImage widget).
class StorageRepo {
  static const lotBucket = 'lot-photos';
  static const workerBucket = 'worker-photos';
  static const slipBucket = 'payment-slips';

  /// Uploads bytes and returns the stored object path.
  Future<String> upload(String bucket, Uint8List bytes, String path,
      {String contentType = 'image/jpeg'}) async {
    await sb.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return path;
  }

  /// Signed URL for display (valid 1 year).
  Future<String> signedUrl(String bucket, String path) =>
      sb.storage.from(bucket).createSignedUrl(path, 60 * 60 * 24 * 365);
}
