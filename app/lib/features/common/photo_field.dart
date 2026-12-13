import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/tokens.dart';

/// A required photo capture tile. Calls [onChanged] with JPEG bytes.
/// Shows a live preview once captured. [existingPath]/[existingBucket]
/// let an edit screen show the current photo.
class PhotoField extends StatefulWidget {
  final String label;
  final ValueChanged<Uint8List?> onChanged;
  final bool required;
  const PhotoField({
    super.key,
    required this.label,
    required this.onChanged,
    this.required = true,
  });

  @override
  State<PhotoField> createState() => _PhotoFieldState();
}

class _PhotoFieldState extends State<PhotoField> {
  Uint8List? _bytes;
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280, // cap both sides so tall phone photos stay small
        imageQuality: 65,
      );
      if (x != null) {
        final b = await x.readAsBytes();
        setState(() => _bytes = b);
        widget.onChanged(b);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _sheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () {
              Navigator.pop(context);
              _pick(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () {
              Navigator.pop(context);
              _pick(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label + (widget.required ? ' *' : ''),
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
        const VGap(Gap.xs),
        GestureDetector(
          onTap: _busy ? null : _sheet,
          child: Container(
            height: 160,
            width: double.infinity,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(Radii.lg),
              border: Border.all(color: scheme.outlineVariant),
              image: _bytes != null
                  ? DecorationImage(image: MemoryImage(_bytes!), fit: BoxFit.cover)
                  : null,
            ),
            child: _busy
                ? const Center(child: CircularProgressIndicator())
                : _bytes == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, color: scheme.primary, size: 30),
                          const VGap(Gap.sm),
                          Text('Tap to add a photo', style: TextStyle(color: scheme.onSurfaceVariant)),
                        ],
                      )
                    : Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: CircleAvatar(
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              icon: const Icon(Icons.edit, color: Colors.white, size: 18),
                              onPressed: _sheet,
                            ),
                          ),
                        ),
                      ),
          ),
        ),
      ],
    );
  }
}
