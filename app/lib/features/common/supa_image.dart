import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../data/storage_repo.dart';

/// Shows an image stored in a private Supabase bucket by resolving a signed URL
/// once per (bucket, path). Tap to view full-screen (zoomable).
class SupaImage extends StatefulWidget {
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
  State<SupaImage> createState() => _SupaImageState();
}

class _SupaImageState extends State<SupaImage> {
  Future<String>? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(SupaImage old) {
    super.didUpdateWidget(old);
    if (old.bucket != widget.bucket || old.path != widget.path) _resolve();
  }

  void _resolve() {
    _url = widget.path.isEmpty ? null : StorageRepo().signedUrl(widget.bucket, widget.path);
  }

  @override
  Widget build(BuildContext context) {
    final ph = _placeholder(context);
    if (_url == null) return ph;
    final img = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (!snap.hasData) return ph;
          return CachedNetworkImage(
            // Key by the photo so a recycled list row (e.g. the incharge lot
            // list) never shows a neighbouring lot's cached image.
            key: ValueKey('${widget.bucket}/${widget.path}'),
            imageUrl: snap.data!,
            cacheKey: '${widget.bucket}/${widget.path}',
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            placeholder: (_, __) => ph,
            errorWidget: (_, __, ___) => ph,
          );
        },
      ),
    );
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullImageView(future: _url!, cacheKey: '${widget.bucket}/${widget.path}'),
      )),
      child: img,
    );
  }

  Widget _placeholder(BuildContext context) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
        child: Icon(Icons.image_outlined, color: Theme.of(context).colorScheme.outline),
      );
}

class _FullImageView extends StatelessWidget {
  final Future<String> future;
  final String cacheKey;
  const _FullImageView({required this.future, required this.cacheKey});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
      body: Center(
        child: FutureBuilder<String>(
          future: future,
          builder: (context, snap) {
            if (!snap.hasData) return const CircularProgressIndicator(color: Colors.white);
            return InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: CachedNetworkImage(
                imageUrl: snap.data!,
                cacheKey: cacheKey,
                fit: BoxFit.contain,
                placeholder: (_, __) => const CircularProgressIndicator(color: Colors.white),
                errorWidget: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54, size: 48),
              ),
            );
          },
        ),
      ),
    );
  }
}
