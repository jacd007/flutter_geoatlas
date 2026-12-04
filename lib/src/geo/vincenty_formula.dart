import 'dart:math' as math;

import 'geo_lat_lng.dart';

/// Vincenty's inverse formula on the WGS84 ellipsoid.
///
/// Internal: use `GeoCalculator.vincenty` or `GeoCalculator.distanceBetween`.
abstract final class VincentyFormula {
  /// WGS84 semi-major axis in meters.
  static const double semiMajorAxis = 6378137;

  /// WGS84 flattening.
  static const double flattening = 1 / 298.257223563;

  /// WGS84 semi-minor axis in meters.
  static const double semiMinorAxis = semiMajorAxis * (1 - flattening);

  static const int _maxIterations = 200;
  static const double _tolerance = 1e-12;

  /// Ellipsoidal distance in meters between [from] and [to], or `null` when
  /// the iteration does not converge (nearly antipodal points).
  static double? distance(GeoLatLng from, GeoLatLng to) {
    const f = flattening;
    // Shortest way round: keep the longitude difference within [-pi, pi]
    // so points on both sides of the antimeridian are handled.
    var lonDelta = to.longitudeInRadians - from.longitudeInRadians;
    if (lonDelta > math.pi) lonDelta -= 2 * math.pi;
    if (lonDelta < -math.pi) lonDelta += 2 * math.pi;
    final reducedLat1 = math.atan((1 - f) * math.tan(from.latitudeInRadians));
    final reducedLat2 = math.atan((1 - f) * math.tan(to.latitudeInRadians));
    final sinU1 = math.sin(reducedLat1);
    final cosU1 = math.cos(reducedLat1);
    final sinU2 = math.sin(reducedLat2);
    final cosU2 = math.cos(reducedLat2);

    var lambda = lonDelta;
    var sinSigma = 0.0;
    var cosSigma = 0.0;
    var sigma = 0.0;
    var cosSqAlpha = 0.0;
    var cos2SigmaM = 0.0;
    var converged = false;

    for (var i = 0; i < _maxIterations; i++) {
      final sinLambda = math.sin(lambda);
      final cosLambda = math.cos(lambda);
      final crossTerm = cosU1 * sinU2 - sinU1 * cosU2 * cosLambda;
      sinSigma = math.sqrt(
        (cosU2 * sinLambda) * (cosU2 * sinLambda) + crossTerm * crossTerm,
      );
      if (sinSigma == 0) return 0; // Coincident points.
      cosSigma = sinU1 * sinU2 + cosU1 * cosU2 * cosLambda;
      sigma = math.atan2(sinSigma, cosSigma);
      final sinAlpha = cosU1 * cosU2 * sinLambda / sinSigma;
      cosSqAlpha = 1 - sinAlpha * sinAlpha;
      // On the equator cosSqAlpha is 0 and the term is defined as 0.
      cos2SigmaM = cosSqAlpha == 0
          ? 0
          : cosSigma - 2 * sinU1 * sinU2 / cosSqAlpha;
      final c = f / 16 * cosSqAlpha * (4 + f * (4 - 3 * cosSqAlpha));
      final previous = lambda;
      lambda =
          lonDelta +
          (1 - c) *
              f *
              sinAlpha *
              (sigma +
                  c *
                      sinSigma *
                      (cos2SigmaM +
                          c * cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM)));
      if (lambda.abs() > math.pi * 1.5) return null; // Diverging.
      if ((lambda - previous).abs() < _tolerance) {
        converged = true;
        break;
      }
    }
    if (!converged) return null;

    const a2 = semiMajorAxis * semiMajorAxis;
    const b2 = semiMinorAxis * semiMinorAxis;
    final uSq = cosSqAlpha * (a2 - b2) / b2;
    final bigA =
        1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
    final bigB = uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));
    final cos2SigmaMSq = cos2SigmaM * cos2SigmaM;
    final deltaSigma =
        bigB *
        sinSigma *
        (cos2SigmaM +
            bigB /
                4 *
                (cosSigma * (-1 + 2 * cos2SigmaMSq) -
                    bigB /
                        6 *
                        cos2SigmaM *
                        (-3 + 4 * sinSigma * sinSigma) *
                        (-3 + 4 * cos2SigmaMSq)));
    return semiMinorAxis * bigA * (sigma - deltaSigma);
  }
}
