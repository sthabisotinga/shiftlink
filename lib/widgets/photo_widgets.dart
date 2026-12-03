import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/photo_service.dart';
import '../theme/brand.dart';

final _photos = PhotoService();

/// Asks for camera or gallery and returns the stored photo path.
Future<String?> pickEvidencePhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ]),
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  try {
    return await _photos.pick(source);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(source == ImageSource.camera ? 'The camera isn\'t available. Choose a photo from your gallery instead.' : 'Couldn\'t open your photos. Check CADRE\'s photo access in Settings.'),
      ));
    }
    return null;
  }
}

class EvidenceThumb extends StatelessWidget {
  const EvidenceThumb({super.key, required this.path, this.size = 84, this.onRemove, this.gallery = const []});

  final String path;
  final double size;
  final VoidCallback? onRemove;

  /// All photos in the set, so the viewer can swipe between them.
  final List<String> gallery;

  @override
  Widget build(BuildContext context) {
    final all = gallery.isEmpty ? [path] : gallery;
    return SizedBox.square(
      dimension: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => PhotoViewer(paths: all, initial: all.indexOf(path)))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Hero(tag: path, child: _image(path, fit: BoxFit.cover)),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            right: -6,
            top: -6,
            child: Material(
              color: Brand.ink,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 14, color: Colors.white)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();
  @override
  Widget build(BuildContext context) =>
      Container(color: Brand.muted, alignment: Alignment.center, child: const Icon(Icons.broken_image_outlined, color: Brand.mutedInk));
}

class PhotoViewer extends StatelessWidget {
  const PhotoViewer({super.key, required this.paths, this.initial = 0});
  final List<String> paths;
  final int initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text('${paths.length} photo${paths.length == 1 ? '' : 's'}')),
      body: PageView(
        controller: PageController(initialPage: initial < 0 ? 0 : initial),
        children: [
          for (final p in paths)
            InteractiveViewer(
              child: Center(child: Hero(tag: p, child: _image(p))),
            ),
        ],
      ),
    );
  }
}

/// A photo on the phone, or one already sent to CADRE (a web link).
Widget _image(String path, {BoxFit? fit}) => path.startsWith('http')
    ? Image.network(path, fit: fit, errorBuilder: (_, _, _) => const _Missing())
    : Image.file(File(path), fit: fit, errorBuilder: (_, _, _) => const _Missing());
