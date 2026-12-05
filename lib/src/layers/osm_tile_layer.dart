import 'package:flutter/widgets.dart';

import '../map/issues/osm_map_issue.dart';
import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import '../projection/osm_tile_calculator.dart';
import '../tiles/osm_offline_tiles.dart'
    if (dart.library.js_interop) '../tiles/osm_offline_tiles_web.dart';
import '../tiles/osm_tile_defaults.dart'
    if (dart.library.js_interop) '../tiles/osm_tile_defaults_web.dart';
import '../tiles/osm_tile_disk_cache.dart';
import '../tiles/osm_tile_downloader.dart';
import '../tiles/osm_tile_loader.dart';
import '../tiles/osm_tile_memory_cache.dart';
import '../tiles/osm_tile_server.dart';
import '../ui/osm_attribution.dart';
import 'osm_tile_fade.dart';
import 'osm_tile_painter.dart';

/// Map layer showing raster tiles from a tile server, usually the base map.
///
/// ```dart
/// OsmMap(layers: [OsmTileLayer(server: OsmTileServer.openStreetMap())]);
/// ```
///
/// Tiles are cached in memory and, except on the web, on disk. The server's
/// attribution is shown in a corner unless [showAttribution] is `false`
/// (only do that if you show it elsewhere: tile providers require it).
///
/// [colorFilter], [darkModeFilter], [opacity] and [fadeInDuration] change
/// how the tiles look:
///
/// ```dart
/// OsmTileLayer(
///   server: OsmTileServer.openStreetMap(),
///   darkModeFilter: OsmTileFilters.dark, // dark map in system dark mode
///   fadeInDuration: const Duration(milliseconds: 200),
/// )
/// ```
class OsmTileLayer extends StatefulWidget {
  /// Creates a tile layer.
  const OsmTileLayer({
    super.key,
    required this.server,
    this.showAttribution = true,
    this.respectSafeArea = true,
    this.preloadBuffer = 1,
    this.maxConcurrentDownloads = 4,
    this.downloader,
    this.diskCache,
    this.memoryCache,
    this.offline,
    this.colorFilter,
    this.darkModeFilter,
    this.opacity = 1,
    this.fadeInDuration = Duration.zero,
  }) : assert(opacity >= 0 && opacity <= 1, 'opacity must be within 0..1');

  /// Where the tiles come from.
  final OsmTileServer server;

  /// Whether to show the server's attribution in the bottom-right corner.
  final bool showAttribution;

  /// Whether the attribution keeps clear of the system bars (see
  /// `OsmAttribution.respectSafeArea`).
  final bool respectSafeArea;

  /// Rings of off-screen tiles loaded in advance around the viewport,
  /// limited to 0..2 so the layer never bulk-downloads (tile servers such
  /// as OpenStreetMap forbid it).
  final int preloadBuffer;

  /// Simultaneous tile loads, limited to 1..6.
  final int maxConcurrentDownloads;

  /// Custom downloader (authentication, tests). By default `dart:io` on
  /// native platforms and `fetch` on the web.
  final OsmTileDownloader? downloader;

  /// Custom disk cache. By default a shared 100 MB cache (none on the web),
  /// or [offline] when given.
  final OsmTileDiskCache? diskCache;

  /// Keeps the tiles the user sees on the device, so the map works without
  /// a connection (see [OsmOfflineTiles]). Ignored on the web and when
  /// [diskCache] is given.
  final OsmOfflineTiles? offline;

  /// Custom memory cache. By default [OsmTileMemoryCache.shared].
  final OsmTileMemoryCache? memoryCache;

  /// Recolors the tiles, for example `OsmTileFilters.grayscale`.
  final ColorFilter? colorFilter;

  /// Used instead of [colorFilter] while the system is in dark mode, for
  /// example `OsmTileFilters.dark`. `null` keeps [colorFilter] in both.
  final ColorFilter? darkModeFilter;

  /// Opacity of the tiles, 0..1, for example to dim them under data.
  final double opacity;

  /// How long a new tile takes to fade in over the enlarged parent.
  /// [Duration.zero] (the default) shows tiles at once.
  final Duration fadeInDuration;

  @override
  State<OsmTileLayer> createState() => _OsmTileLayerState();
}

class _OsmTileLayerState extends State<OsmTileLayer>
    with SingleTickerProviderStateMixin {
  OsmTileFade? _fade;

  OsmTileLoader? _loader;
  OsmTileDownloader? _ownDownloader;
  OsmMapController? _controller;
  Size _viewport = Size.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = OsmMapScope.of(context);
    _viewport = scope.viewportSize;
    if (scope.controller != _controller) {
      _controller?.removeListener(_updateNeededTiles);
      _controller = scope.controller..addListener(_updateNeededTiles);
    }
    if (_loader == null) _setLoader(_createLoader());
    _updateNeededTiles();
  }

  void _setLoader(OsmTileLoader loader) {
    _loader?.networkUnavailable.removeListener(_reportNetwork);
    _loader?.dispose();
    _loader = loader..networkUnavailable.addListener(_reportNetwork);
  }

  void _reportNetwork() {
    final controller = _controller;
    final loader = _loader;
    if (controller == null || loader == null) return;
    if (loader.networkUnavailable.value) {
      controller.reportIssue(const OsmMapTilesUnavailable());
    } else {
      controller.clearIssues((issue) => issue is OsmMapTilesUnavailable);
    }
  }

  @override
  void didUpdateWidget(OsmTileLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.server != widget.server ||
        oldWidget.downloader != widget.downloader ||
        oldWidget.diskCache != widget.diskCache ||
        oldWidget.memoryCache != widget.memoryCache ||
        oldWidget.offline != widget.offline ||
        oldWidget.maxConcurrentDownloads != widget.maxConcurrentDownloads) {
      if (oldWidget.server.userAgent != widget.server.userAgent ||
          widget.downloader != null) {
        _ownDownloader?.close();
        _ownDownloader = null;
      }
      _setLoader(_createLoader());
      _updateNeededTiles();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_updateNeededTiles);
    _controller?.clearIssues((issue) => issue is OsmMapTilesUnavailable);
    _loader?.networkUnavailable.removeListener(_reportNetwork);
    _loader?.dispose();
    _ownDownloader?.close();
    _fade?.dispose();
    super.dispose();
  }

  OsmTileLoader _createLoader() => OsmTileLoader(
    server: widget.server,
    downloader:
        widget.downloader ??
        (_ownDownloader ??= OsmTileDefaults.createDownloader(
          userAgent: widget.server.userAgent,
        )),
    memoryCache: widget.memoryCache ?? OsmTileMemoryCache.shared,
    diskCache:
        widget.diskCache ??
        (OsmOfflineTiles.isSupported ? widget.offline : null) ??
        OsmTileDefaults.diskCache,
    maxConcurrentDownloads: widget.maxConcurrentDownloads.clamp(1, 6),
  );

  void _updateNeededTiles() {
    final controller = _controller;
    final loader = _loader;
    if (controller == null || loader == null || _viewport.isEmpty) return;
    final camera = controller.camera;
    final server = widget.server;
    loader.setNeeded(
      OsmTileCalculator.visibleTiles(
        center: camera.center,
        zoom: camera.zoom,
        tileZoom: OsmTileCalculator.tileZoomFor(
          camera.zoom,
          minZoom: server.minZoom,
          maxZoom: server.maxZoom,
        ),
        // A rotated map shows the corners of a larger north-up box.
        viewport: camera.rotatedViewportSize(_viewport),
        buffer: widget.preloadBuffer.clamp(0, 2),
      ),
    );
  }

  OsmTileFade? _fadeFor(Duration duration) {
    if (duration <= Duration.zero) return null;
    final fade = _fade ??= OsmTileFade(duration: duration, vsync: this);
    if (fade.duration != duration) fade.duration = duration;
    return fade;
  }

  @override
  Widget build(BuildContext context) {
    final attribution = widget.server.attribution;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: OsmTilePainter(
              controller: _controller!,
              loader: _loader!,
              server: widget.server,
              colorFilter:
                  widget.darkModeFilter != null &&
                      MediaQuery.maybePlatformBrightnessOf(context) ==
                          Brightness.dark
                  ? widget.darkModeFilter
                  : widget.colorFilter,
              opacity: widget.opacity,
              fade: _fadeFor(widget.fadeInDuration),
            ),
          ),
        ),
        if (widget.showAttribution && attribution != null)
          OsmAttribution(
            text: attribution,
            respectSafeArea: widget.respectSafeArea,
          ),
      ],
    );
  }
}
