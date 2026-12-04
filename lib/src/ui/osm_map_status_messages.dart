import 'package:flutter/foundation.dart' show immutable;

/// Texts of an `OsmMapStatusBanner`. English by default; use
/// [OsmMapStatusMessages.spanish] or pass your own translations.
@immutable
final class OsmMapStatusMessages {
  /// Creates the texts (English defaults).
  const OsmMapStatusMessages({
    this.noPermission = 'Allow location access to see where you are.',
    this.noPermissionForever =
        'Location access is off for this app. Turn it on in Settings.',
    this.locationDisabled = 'Location is turned off on this device.',
    this.tilesUnavailable = 'No connection. The map may be incomplete.',
    this.allowAction = 'Allow',
    this.settingsAction = 'Settings',
  });

  /// Spanish texts.
  const OsmMapStatusMessages.spanish()
    : noPermission = 'Permite el acceso a la ubicación para ver dónde estás.',
      noPermissionForever =
          'La ubicación está desactivada para esta app. Actívala en Ajustes.',
      locationDisabled = 'La ubicación está desactivada en el dispositivo.',
      tilesUnavailable = 'Sin conexión. El mapa puede estar incompleto.',
      allowAction = 'Permitir',
      settingsAction = 'Ajustes';

  /// Permission missing, can be requested.
  final String noPermission;

  /// Permission denied permanently.
  final String noPermissionForever;

  /// Location off for the device.
  final String locationDisabled;

  /// Tiles cannot be downloaded.
  final String tilesUnavailable;

  /// Button that asks for permission.
  final String allowAction;

  /// Button that opens the system settings.
  final String settingsAction;
}
