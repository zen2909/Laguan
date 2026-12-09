import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'local_library.dart';

/// Artwork bytes per track and decode size, so list scrolling does not refetch.
final _artworkCache = <String, Future<Uint8List?>>{};

class AlbumArt extends StatelessWidget {
  const AlbumArt({
    super.key,
    required this.id,
    this.albumId = '',
    this.size = 48,
  });

  final String id;
  final String albumId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final key = '$id@$pixels';
    return SizedBox.square(
      dimension: size,
      child: FutureBuilder<Uint8List?>(
        future: _artworkCache.putIfAbsent(key, () {
          if (_artworkCache.length > 300) {
            _artworkCache.remove(_artworkCache.keys.first);
          }
          return LocalLibrary.artwork(id: id, albumId: albumId, size: pixels);
        }),
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return Icon(Icons.album, size: size * 0.8);
          return ClipRRect(
            borderRadius: BorderRadius.circular(size / 12),
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: pixels,
              gaplessPlayback: true,
            ),
          );
        },
      ),
    );
  }
}
