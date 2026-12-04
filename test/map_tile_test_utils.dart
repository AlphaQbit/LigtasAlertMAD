import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps the real map/tile lifecycle, but never requests network images.
class ControlledTileProvider extends TileProvider {
  final _pending = Completer<ImageInfo>();
  late final _image = _PendingTileImage(_pending.future);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _image;

  void fail([Object? error]) =>
      _pending.completeError(error ?? StateError('injected tile failure'));

  Future<void> succeed(WidgetTester tester) async {
    final image = await tester.runAsync(() => createTestImage());
    _pending.complete(ImageInfo(image: image!));
  }
}

class _PendingTileImage extends ImageProvider<_PendingTileImage> {
  const _PendingTileImage(this.image);

  final Future<ImageInfo> image;

  @override
  Future<_PendingTileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingTileImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(image);
}

/// Independent repeatable image streams exercise real TileImage recovery.
class RecoverableTileProvider extends TileProvider {
  final _images = <TileCoordinates, _RecoverableTileImage>{};

  List<TileCoordinates> get coordinates => _images.keys.toList();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _images.putIfAbsent(coordinates, _RecoverableTileImage.new);

  void fail({TileCoordinates? only}) {
    for (final entry in _images.entries.toList()) {
      if (only == null || entry.key == only) entry.value.stream.fail();
    }
  }

  Future<void> succeed(WidgetTester tester, {TileCoordinates? only}) async {
    final image = await tester.runAsync(() => createTestImage());
    for (final entry in _images.entries.toList()) {
      if (only == null || entry.key == only) {
        entry.value.stream.succeed(ImageInfo(image: image!.clone()));
      }
    }
    image!.dispose();
  }
}

class _RecoverableTileImage extends ImageProvider<_RecoverableTileImage> {
  final stream = _RecoverableTileStream();

  @override
  Future<_RecoverableTileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _RecoverableTileImage key,
    ImageDecoderCallback decode,
  ) => stream;
}

class _RecoverableTileStream extends ImageStreamCompleter {
  void succeed(ImageInfo image) => setImage(image);

  void fail() => reportError(
    context: ErrorDescription('controlled tile recovery test'),
    exception: StateError('injected recoverable tile failure'),
    stack: StackTrace.current,
    silent: true,
  );
}
