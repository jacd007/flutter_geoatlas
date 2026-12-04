import 'dart:async';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:material_ui/material_ui.dart';

/// Buttons for each GPS call and a log of the results.
class GpsDemoPage extends StatefulWidget {
  /// Creates the page.
  const GpsDemoPage({super.key});

  @override
  State<GpsDemoPage> createState() => _GpsDemoPageState();
}

class _GpsDemoPageState extends State<GpsDemoPage> {
  final List<String> _log = [];
  StreamSubscription<GpsPositionResult>? _subscription;

  void _add(String line) => setState(() => _log.insert(0, line));

  String _describe(GpsPositionResult result) => switch (result) {
    GpsPositionFound(:final position) =>
      '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)} '
          '±${position.accuracyMeters.toStringAsFixed(0)} m',
    GpsPositionPermissionDenied(:final status) => 'Permission: $status',
    GpsPositionServiceDisabled() => 'Location is turned off',
    GpsPositionTimeout() => 'Timed out',
    GpsPositionUnavailable(:final message) => 'Unavailable: $message',
  };

  Future<void> _checkPermission() async =>
      _add('Check: ${await GpsPermission.check()}');

  Future<void> _requestPermission() async =>
      _add('Ensure: ${await GpsPermission.ensureGranted()}');

  Future<void> _currentPosition() async {
    _add('Locating…');
    _add(
      'Current: ${_describe(await GpsLocator.instance.getCurrentPosition())}',
    );
  }

  Future<void> _toggleWatch() async {
    final subscription = _subscription;
    if (subscription != null) {
      await subscription.cancel();
      setState(() => _subscription = null);
      _add('Stopped');
      return;
    }
    setState(() {
      _subscription = GpsLocator.instance
          .watchPosition(settings: const GpsSettings(distanceFilterMeters: 2))
          .listen((result) => _add('Stream: ${_describe(result)}'));
    });
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('flutter_geoatlas GPS')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonal(
                onPressed: _checkPermission,
                child: const Text('Check permission'),
              ),
              FilledButton.tonal(
                onPressed: _requestPermission,
                child: const Text('Ask permission'),
              ),
              FilledButton(
                onPressed: _currentPosition,
                child: const Text('Current position'),
              ),
              FilledButton(
                onPressed: _toggleWatch,
                child: Text(_subscription == null ? 'Watch' : 'Stop watching'),
              ),
              const OutlinedButton(
                onPressed: GpsPermission.openAppSettings,
                child: Text('App settings'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: _log.length,
            itemBuilder: (context, index) =>
                ListTile(dense: true, title: Text(_log[index])),
          ),
        ),
      ],
    ),
  );
}
