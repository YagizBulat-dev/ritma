import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';
import '../../data/models/track_point.dart';

/// Harita kamerasının rota noktalarına nasıl tepki vereceği.
enum ActivityMapFitMode {
  /// Otomatik kamera hareketi yok; kullanıcı kontrolünde.
  none,

  /// Rota noktalarının tümünü gösterecek şekilde kamerayı uydurur
  /// (özet / detay ekranları için).
  fitBounds,

  /// Son noktayı merkez alır, yakınlaştırmayı korur (canlı kayıt için).
  followLast,
}

/// Rota noktalarını çizen yeniden kullanılabilir harita görünümü.
///
/// OpenStreetMap raster tile katmanı kullanır — API anahtarı gerektiren bir
/// provider eklenmez. Rota boş ya da tek noktalıysa **crash üretmez**:
/// boş rota güvenli bir varsayılan merkez + yer tutucu mesaj gösterir, tek
/// nokta o noktaya odaklanır. Tile yüklenemezse (çevrimdışı / ağ hatası)
/// küçük bir uyarı bandı gösterilir.
class ActivityMapView extends StatefulWidget {
  const ActivityMapView({
    super.key,
    required this.points,
    this.fitMode = ActivityMapFitMode.fitBounds,
    this.showStartEndMarkers = false,
    this.showCurrentMarker = false,
    this.routeColor = AppColors.teal,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.placeholderMessage = 'Rota verisi yok',
  });

  /// Çizilecek rota noktaları. Boş / tek elemanlı liste güvenle işlenir.
  final List<TrackPoint> points;

  /// Kamera davranışı (bkz. [ActivityMapFitMode]).
  final ActivityMapFitMode fitMode;

  /// true ise başlangıç ve bitiş noktalarına bayrak markerları eklenir
  /// (yalnızca en az 2 nokta varken).
  final bool showStartEndMarkers;

  /// true ise son (güncel) noktaya bir konum markerı eklenir (canlı kayıt).
  final bool showCurrentMarker;

  /// Rota polyline rengi.
  final Color routeColor;

  /// Verilirse harita bu yükseklikte, genişlik ekranı kaplayacak şekilde
  /// boyutlandırılır; verilmezse ebeveyn kısıtına uyar (örn. `Expanded`).
  final double? height;

  final BorderRadius? borderRadius;

  /// Rota boşken gösterilecek mesaj.
  final String placeholderMessage;

  /// Açık tile katmanı URL şablonu (OpenStreetMap, anahtar gerektirmez).
  static const String kOsmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Güvenli varsayılan merkez (İstanbul) — GPS noktası yokken kullanılır.
  static const LatLng kFallbackCenter = LatLng(41.0082, 28.9784);

  @override
  State<ActivityMapView> createState() => _ActivityMapViewState();
}

class _ActivityMapViewState extends State<ActivityMapView> {
  final MapController _mapController = MapController();
  bool _tileError = false;

  int _lastFittedCount = -1;
  LatLng? _lastFollowed;

  List<LatLng> get _latLngs => [
    for (final p in widget.points) LatLng(p.latitude, p.longitude),
  ];

  LatLng get _initialCenter =>
      _latLngs.isNotEmpty ? _latLngs.first : ActivityMapView.kFallbackCenter;

  double get _initialZoom => _latLngs.length <= 1 ? 16 : 12;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateCamera());
  }

  @override
  void didUpdateWidget(covariant ActivityMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fitMode != widget.fitMode) {
      _lastFittedCount = -1;
      _lastFollowed = null;
    }
    if (!listEquals(oldWidget.points, widget.points) ||
        oldWidget.fitMode != widget.fitMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateCamera());
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _updateCamera() {
    if (!mounted) return;
    final points = _latLngs;
    switch (widget.fitMode) {
      case ActivityMapFitMode.none:
        break;
      case ActivityMapFitMode.fitBounds:
        _fitBounds(points);
      case ActivityMapFitMode.followLast:
        _followLast(points);
    }
  }

  void _fitBounds(List<LatLng> points) {
    if (points.length == _lastFittedCount) return;
    _lastFittedCount = points.length;
    if (points.isEmpty) {
      _mapController.move(ActivityMapView.kFallbackCenter, _initialZoom);
      return;
    }
    if (points.length == 1) {
      _mapController.move(points.first, 16);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(56),
        maxZoom: 18,
        minZoom: 12,
      ),
    );
  }

  void _followLast(List<LatLng> points) {
    if (points.isEmpty) {
      if (_lastFollowed != null) {
        _lastFollowed = null;
        _mapController.move(ActivityMapView.kFallbackCenter, _initialZoom);
      }
      return;
    }
    final last = points.last;
    if (_lastFollowed == last) return;
    _lastFollowed = last;
    if (points.length == 1) {
      _mapController.move(last, 17);
    } else {
      final zoom = _mapController.camera.zoom;
      _mapController.move(last, zoom);
    }
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (!mounted || _tileError) return;
    setState(() => _tileError = true);
  }

  @override
  Widget build(BuildContext context) {
    final latLngs = _latLngs;

    final map = FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _initialCenter,
        initialZoom: _initialZoom,
        minZoom: 3,
        maxZoom: 19,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: ActivityMapView.kOsmTileUrlTemplate,
          userAgentPackageName: 'dev.ritma.app',
          errorTileCallback: _onTileError,
          evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
        ),
        if (latLngs.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: latLngs,
                strokeWidth: 4,
                color: widget.routeColor,
                strokeCap: StrokeCap.round,
                strokeJoin: StrokeJoin.round,
              ),
            ],
          ),
        if (widget.showCurrentMarker && latLngs.isNotEmpty)
          MarkerLayer(markers: [_currentMarker(latLngs.last)]),
        if (widget.showStartEndMarkers && latLngs.length >= 2) ...[
          MarkerLayer(markers: [_startMarker(latLngs.first)]),
          MarkerLayer(markers: [_endMarker(latLngs.last)]),
        ],
      ],
    );

    final content = Stack(
      children: [
        Positioned.fill(child: map),
        if (latLngs.isEmpty)
          Positioned.fill(
            child: _EmptyOverlay(message: widget.placeholderMessage),
          ),
        if (_tileError)
          const Positioned(left: 8, top: 8, right: 8, child: _OfflineBanner()),
      ],
    );

    final clipped = ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: content,
    );

    final height = widget.height;
    if (height != null) {
      return SizedBox(height: height, width: double.infinity, child: clipped);
    }
    return clipped;
  }

  Marker _startMarker(LatLng point) => Marker(
    point: point,
    width: 26,
    height: 26,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.teal,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: const Icon(Icons.flag, color: Colors.white, size: 13),
    ),
  );

  Marker _endMarker(LatLng point) => Marker(
    point: point,
    width: 26,
    height: 26,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.stone,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: const Icon(Icons.flag, color: Colors.white, size: 13),
    ),
  );

  Marker _currentMarker(LatLng point) => Marker(
    point: point,
    width: 20,
    height: 20,
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.teal,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
    ),
  );
}

class _EmptyOverlay extends StatelessWidget {
  const _EmptyOverlay({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.route_outlined,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                message,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 6,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off, size: 15, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Harita çevrimdışı görüntüleniyor',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
