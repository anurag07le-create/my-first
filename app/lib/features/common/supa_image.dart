import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../data/storage_repo.dart';

/// Shows an image stored in a private Supabase bucket by resolving a signed URL.
class SupaImage extends StatelessWidget {
  final String bucket;
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;

  const SupaImage({
    super.key,
    required this.bucket,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final ph = _placeholder(context);
    if (path.isEmpty) return ph;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: FutureBuilder<String>(
        future: StorageRepo().signedUrl(bucket, path),
        builder: (context, snap) {
          if (!snap.hasData) return ph;
          return CachedNetworkImage(
            imageUrl: snap.data!,
            width: width,
            height: height,
            fit: fit,
            placeholder: (_, __) => ph,
            errorWidget: (_, __, ___) => ph,
          );
        },
      ),
    );
  }

  Widget _placeholder(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(Icons.image_outlined, color: Theme.of(context).colorScheme.outline),
      );
}
