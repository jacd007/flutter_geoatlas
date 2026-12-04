package com.geoatlas.flutter_geoatlas

import android.location.Location
import android.os.Build

/** Converts a Location into the map format decoded by Dart's GpsPositionCodec. */
object GpsLocationEncoder {
    fun encode(location: Location): Map<String, Any?> {
        val map = HashMap<String, Any?>()
        map["latitude"] = location.latitude
        map["longitude"] = location.longitude
        map["timestampMs"] = location.time
        if (location.hasAccuracy()) map["accuracy"] = location.accuracy.toDouble()
        if (location.hasAltitude()) map["altitude"] = location.altitude
        if (location.hasBearing()) map["heading"] = location.bearing.toDouble()
        if (location.hasSpeed()) map["speed"] = location.speed.toDouble()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (location.hasVerticalAccuracy()) {
                map["altitudeAccuracy"] = location.verticalAccuracyMeters.toDouble()
            }
            if (location.hasBearingAccuracy()) {
                map["headingAccuracy"] = location.bearingAccuracyDegrees.toDouble()
            }
            if (location.hasSpeedAccuracy()) {
                map["speedAccuracy"] = location.speedAccuracyMetersPerSecond.toDouble()
            }
        }
        map["isMocked"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            location.isMock
        } else {
            @Suppress("DEPRECATION")
            location.isFromMockProvider
        }
        return map
    }
}
