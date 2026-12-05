import 'package:flutter/widgets.dart';

import '../map/issues/osm_map_issue.dart';
import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';
import 'osm_map_status_banner_card.dart';
import 'osm_map_status_messages.dart';
import 'osm_safe_area.dart';

/// Shows the most important current [OsmMapIssue] at the top of the map,
/// with a button to fix it when possible (ask for permission, open the
/// settings). Hidden when there is no issue.
///
/// ```dart
/// OsmMap(
///   layers: [
///     tiles,
///     const OsmUserLocationLayer(),
///     const OsmMapStatusBanner(messages: OsmMapStatusMessages.spanish()),
///   ],
/// )
/// ```
///
/// Use [builder] for a completely custom look.
class OsmMapStatusBanner extends StatelessWidget implements OsmMapOverlay {
  /// Creates the banner.
  const OsmMapStatusBanner({
    super.key,
    this.messages = const OsmMapStatusMessages(),
    this.alignment = Alignment.topCenter,
    this.padding = const EdgeInsets.all(12),
    this.respectSafeArea = true,
    this.builder,
  });

  /// Texts.
  final OsmMapStatusMessages messages;

  /// Where the banner sits.
  final AlignmentGeometry alignment;

  /// Space between the banner and the map edge.
  final EdgeInsetsGeometry padding;

  /// Add the system insets (notch, status bar, home indicator) to the
  /// padding, so it stays visible on a full-screen map. Turn it off when
  /// the map does not reach the screen edges.
  final bool respectSafeArea;

  /// Builds a custom banner for the given issue instead of the default one.
  final Widget Function(BuildContext context, OsmMapIssue issue)? builder;

  /// The issue to show: the first location issue, otherwise the tiles
  /// issue, or `null` when there is none.
  static OsmMapIssue? mostImportant(List<OsmMapIssue> issues) {
    for (final issue in issues) {
      if (issue is! OsmMapTilesUnavailable) return issue;
    }
    return issues.isEmpty ? null : issues.first;
  }

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    return ValueListenableBuilder<List<OsmMapIssue>>(
      valueListenable: controller.issues,
      builder: (context, issues, _) {
        final issue = mostImportant(issues);
        if (issue == null) return const SizedBox.shrink();
        final custom = builder;
        return Align(
          alignment: alignment,
          child: Padding(
            padding: OsmSafeArea.pad(
              context,
              padding,
              enabled: respectSafeArea,
            ),
            child: custom != null
                ? custom(context, issue)
                : OsmMapStatusBannerCard(issue: issue, messages: messages),
          ),
        );
      },
    );
  }
}
