import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gps_platform.dart';

void main() {
  late FakeGpsPlatform platform;
  final locator = GpsLocator.instance;

  setUp(() => GpsPlatform.instance = platform = FakeGpsPlatform());
  tearDown(locator.reset);

  group('getCurrentPosition', () {
    test('returns the position and remembers it', () async {
      final position = FakeGpsPlatform.position(40, -3, 0);
      platform.currentResult = GpsPositionFound(position);
      expect(await locator.getCurrentPosition(), GpsPositionFound(position));
      expect(locator.lastPosition, position);
    });

    test('asks for permission first when allowed to', () async {
      platform
        ..permission = const GpsPermissionDenied()
        ..currentResult = GpsPositionFound(FakeGpsPlatform.position(1, 1, 0));
      expect(await locator.getCurrentPosition(), isA<GpsPositionFound>());
      expect(platform.requestCount, 1);
    });

    test(
      'reports denial without asking when requestPermission is false',
      () async {
        platform.permission = const GpsPermissionDenied();
        expect(
          await locator.getCurrentPosition(requestPermission: false),
          const GpsPositionPermissionDenied(GpsPermissionDenied()),
        );
        expect(platform.requestCount, 0);
      },
    );

    test('reports a disabled service', () async {
      platform.serviceEnabled = false;
      expect(
        await locator.getCurrentPosition(),
        const GpsPositionServiceDisabled(),
      );
    });

    test('passes platform failures through', () async {
      platform.currentResult = const GpsPositionTimeout();
      expect(await locator.getCurrentPosition(), const GpsPositionTimeout());
      expect(locator.lastPosition, isNull);
    });
  });

  group('getLastKnownPosition', () {
    test('returns the cached fix when allowed', () async {
      platform.lastKnown = FakeGpsPlatform.position(1, 2, 0);
      expect(await locator.getLastKnownPosition(), platform.lastKnown);
    });

    test('returns null without permission and never asks', () async {
      platform
        ..lastKnown = FakeGpsPlatform.position(1, 2, 0)
        ..permission = const GpsPermissionDenied();
      expect(await locator.getLastKnownPosition(), isNull);
      expect(platform.requestCount, 0);
    });
  });

  group('watchPosition', () {
    test(
      'starts the platform stream on listen and stops it on cancel',
      () async {
        final results = <GpsPositionResult>[];
        final subscription = locator.watchPosition().listen(results.add);
        await pumpEventQueue();
        expect(platform.hasActiveStream, isTrue);
        expect(locator.isWatching, isTrue);

        platform.emit(GpsPositionFound(FakeGpsPlatform.position(1, 1, 0)));
        await pumpEventQueue();
        expect(results, [GpsPositionFound(FakeGpsPlatform.position(1, 1, 0))]);
        expect(locator.lastPosition, FakeGpsPlatform.position(1, 1, 0));

        await subscription.cancel();
        await pumpEventQueue();
        expect(platform.hasActiveStream, isFalse);
        expect(locator.isWatching, isFalse);
      },
    );

    test('emits the denial and closes when permission is missing', () async {
      platform..permission = const GpsPermissionDeniedForever();
      final results = await locator.watchPosition().toList();
      expect(results, const [
        GpsPositionPermissionDenied(GpsPermissionDeniedForever()),
      ]);
      expect(platform.startedStreams, isEmpty);
    });

    test('keeps the stream open on runtime errors', () async {
      final results = <GpsPositionResult>[];
      final subscription = locator.watchPosition().listen(results.add);
      await pumpEventQueue();
      platform.emit(const GpsPositionServiceDisabled());
      platform.emit(GpsPositionFound(FakeGpsPlatform.position(1, 1, 0)));
      await pumpEventQueue();
      expect(results, [
        const GpsPositionServiceDisabled(),
        GpsPositionFound(FakeGpsPlatform.position(1, 1, 0)),
      ]);
      await subscription.cancel();
    });

    test('applies the distance filter per subscriber', () async {
      final results = <GpsPositionResult>[];
      final subscription = locator
          .watchPosition(
            settings: const GpsSettings(
              distanceFilterMeters: 100,
              interval: Duration.zero,
            ),
          )
          .listen(results.add);
      await pumpEventQueue();
      platform
        ..emit(GpsPositionFound(FakeGpsPlatform.position(0, 0, 0)))
        // ~11 m away: dropped.
        ..emit(GpsPositionFound(FakeGpsPlatform.position(0.0001, 0, 1)))
        // ~111 m away from the first: delivered.
        ..emit(GpsPositionFound(FakeGpsPlatform.position(0.001, 0, 2)));
      await pumpEventQueue();
      expect(results, [
        GpsPositionFound(FakeGpsPlatform.position(0, 0, 0)),
        GpsPositionFound(FakeGpsPlatform.position(0.001, 0, 2)),
      ]);
      await subscription.cancel();
    });

    test('applies the interval per subscriber', () async {
      final results = <GpsPositionResult>[];
      final subscription = locator
          .watchPosition(
            settings: const GpsSettings(interval: Duration(seconds: 5)),
          )
          .listen(results.add);
      await pumpEventQueue();
      for (var second = 0; second <= 10; second++) {
        platform.emit(GpsPositionFound(FakeGpsPlatform.position(0, 0, second)));
      }
      await pumpEventQueue();
      expect(results.length, 3); // seconds 0, 5 and 10
      await subscription.cancel();
    });

    test(
      'shares one platform stream with the most demanding settings',
      () async {
        final slow = locator
            .watchPosition(
              settings: const GpsSettings(
                accuracy: GpsAccuracy.low,
                interval: Duration(seconds: 10),
              ),
            )
            .listen((_) {});
        await pumpEventQueue();
        final fast = locator
            .watchPosition(
              settings: const GpsSettings(
                accuracy: GpsAccuracy.best,
                distanceFilterMeters: 5,
              ),
            )
            .listen((_) {});
        await pumpEventQueue();

        expect(platform.startedStreams, const [
          GpsSettings(
            accuracy: GpsAccuracy.low,
            interval: Duration(seconds: 10),
          ),
          GpsSettings(accuracy: GpsAccuracy.best),
        ]);
        expect(platform.hasActiveStream, isTrue);

        // Back to the remaining subscriber's settings.
        await fast.cancel();
        await pumpEventQueue();
        expect(
          platform.startedStreams.last,
          const GpsSettings(
            accuracy: GpsAccuracy.low,
            interval: Duration(seconds: 10),
          ),
        );

        await slow.cancel();
        await pumpEventQueue();
        expect(platform.hasActiveStream, isFalse);
      },
    );

    test(
      'cancelling before permission resolves never starts the stream',
      () async {
        // The permission check is asynchronous; cancel before it completes.
        final subscription = locator.watchPosition().listen((_) {});
        await subscription.cancel();
        await pumpEventQueue();
        expect(platform.startedStreams, isEmpty);
      },
    );
  });
}
