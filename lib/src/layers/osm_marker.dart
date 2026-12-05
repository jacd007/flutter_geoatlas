import 'package:flutter/widgets.dart';

import '../geo/geo_lat_lng.dart';
import 'osm_marker_builder.dart';

/// A widget pinned to a coordinate, drawn by an `OsmMarkerLayer`.
///
/// The widget comes from, in order of preference: [builder], [child], the
/// layer's `markerBuilder`, or a default red pin.
///
/// ```dart
/// OsmMarker(
///   position: const GeoLatLng(40.4168, -3.7038),
///   size: const Size(48, 48),
///   builder: (context, marker) => const Icon(Icons.local_cafe),
///   onTap: () => print('Coffee!'),
/// )
/// ```
///
/// [anchor] is the point of the widget placed on [position]. The default,
/// bottom center, suits pin icons; use [Alignment.center] for dots or
/// avatars.
@immutable
class OsmMarker {
  /// Creates a marker.
  const OsmMarker({
    required this.position,
    this.child,
    this.builder,
    this.size = const Size(40, 40),
    this.anchor = Alignment.bottomCenter,
    this.onTap,
    this.id,
    this.data,
    this.semanticLabel,
  });

  /// Where the marker is.
  final GeoLatLng position;

  /// Fixed widget for this marker.
  final Widget? child;

  /// Builds the widget for this marker. Takes precedence over [child].
  final OsmMarkerBuilder? builder;

  /// Size of the widget in logical pixels.
  final Size size;

  /// Point of the widget that sits exactly on [position].
  final Alignment anchor;

  /// Called when the marker is tapped. The tap does not reach the map.
  final VoidCallback? onTap;

  /// Your identifier, handy in callbacks and builders. When set it must be
  /// unique within the layer; it keeps the widget state of the marker.
  final Object? id;

  /// Any data you want to attach, for example the model it represents.
  final Object? data;

  /// What screen readers announce for the marker, for example
  /// "Café Central, open". Without it the marker's widget is read as is
  /// (a default pin reads nothing).
  final String? semanticLabel;

  /// Copy with the given fields replaced.
  OsmMarker copyWith({
    GeoLatLng? position,
    Widget? child,
    OsmMarkerBuilder? builder,
    Size? size,
    Alignment? anchor,
    VoidCallback? onTap,
    Object? id,
    Object? data,
    String? semanticLabel,
  }) => OsmMarker(
    position: position ?? this.position,
    child: child ?? this.child,
    builder: builder ?? this.builder,
    size: size ?? this.size,
    anchor: anchor ?? this.anchor,
    onTap: onTap ?? this.onTap,
    id: id ?? this.id,
    data: data ?? this.data,
    semanticLabel: semanticLabel ?? this.semanticLabel,
  );
}
