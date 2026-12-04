import 'dart:async';

import 'package:flutter/widgets.dart';

import '../gps/gps_locator.dart';
import '../gps/gps_permission.dart';
import '../map/issues/osm_map_issue.dart';
import 'osm_map_status_messages.dart';

/// The default card of an `OsmMapStatusBanner`: a message and, when the
/// issue can be fixed from the app, an action button.
class OsmMapStatusBannerCard extends StatelessWidget {
  /// Creates the card for [issue].
  const OsmMapStatusBannerCard({
    super.key,
    required this.issue,
    this.messages = const OsmMapStatusMessages(),
  });

  /// Problem to describe.
  final OsmMapIssue issue;

  /// Texts.
  final OsmMapStatusMessages messages;

  @override
  Widget build(BuildContext context) {
    final (
      String text,
      String? action,
      Future<void> Function()? fix,
    ) = switch (issue) {
      OsmMapNoLocationPermission(needsSettings: true) => (
        messages.noPermissionForever,
        messages.settingsAction,
        () async => GpsPermission.openAppSettings(),
      ),
      OsmMapNoLocationPermission() => (
        messages.noPermission,
        messages.allowAction,
        () async {
          final status = await GpsPermission.request();
          // Get a fix now so the layers see the new permission.
          if (status.isGranted) {
            await GpsLocator.instance.getCurrentPosition();
          }
        },
      ),
      OsmMapLocationDisabled() => (
        messages.locationDisabled,
        messages.settingsAction,
        () async => GpsPermission.openLocationSettings(),
      ),
      OsmMapTilesUnavailable() => (messages.tilesUnavailable, null, null),
    };
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xF2323232),
          borderRadius: BorderRadius.all(Radius.circular(10)),
          boxShadow: [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 14,
                    height: 1.3,
                  ),
                ),
              ),
              if (action != null && fix != null) ...[
                const SizedBox(width: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => unawaited(fix()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      action,
                      style: const TextStyle(
                        color: Color(0xFF80CBFF),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
