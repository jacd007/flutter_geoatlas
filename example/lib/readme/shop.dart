import 'package:flutter_geoatlas/flutter_geoatlas.dart';

/// Example model for the README marker sample.
class Shop {
  /// Creates a shop.
  const Shop({required this.id, required this.position, required this.isOpen});

  /// Identifier.
  final String id;

  /// Location.
  final GeoLatLng position;

  /// Whether it is open now.
  final bool isOpen;
}
