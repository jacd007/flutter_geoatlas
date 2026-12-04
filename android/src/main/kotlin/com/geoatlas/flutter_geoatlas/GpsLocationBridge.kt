package com.geoatlas.flutter_geoatlas

import android.content.Context
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.location.LocationRequest
import android.os.Build
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** Location access through the platform LocationManager (no Play Services). */
class GpsLocationBridge(private val context: Context) {
    private val locationManager =
        context.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val permissions = GpsPermissionBridge(context)
    private val activeRequests = mutableSetOf<GpsSingleFixRequest>()

    fun hasAnyPermission(): Boolean = permissions.hasAnyPermission()

    fun isServiceEnabled(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            locationManager.isLocationEnabled
        } else {
            locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }

    /**
     * Best enabled provider the app may use: the fused provider on Android
     * 12+, otherwise GPS for precise requests and network for the rest.
     */
    fun selectProvider(options: GpsRequestOptions): String? {
        val enabled = try {
            locationManager.getProviders(true)
        } catch (error: SecurityException) {
            return null
        }
        val fine = permissions.hasFinePermission()
        val gps = LocationManager.GPS_PROVIDER
        val network = LocationManager.NETWORK_PROVIDER
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            LocationManager.FUSED_PROVIDER in enabled
        ) {
            return LocationManager.FUSED_PROVIDER
        }
        if (options.wantsPrecise && fine && gps in enabled) return gps
        if (network in enabled) return network
        if (fine && gps in enabled) return gps
        return null
    }

    /** Registers [listener] for updates on the main looper. */
    @Throws(SecurityException::class)
    fun startUpdates(provider: String, options: GpsRequestOptions, listener: LocationListener) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val quality = when (options.accuracy) {
                "high", "best" -> LocationRequest.QUALITY_HIGH_ACCURACY
                "medium" -> LocationRequest.QUALITY_BALANCED_POWER_ACCURACY
                else -> LocationRequest.QUALITY_LOW_POWER
            }
            val request = LocationRequest.Builder(options.intervalMs)
                .setQuality(quality)
                .setMinUpdateDistanceMeters(options.distanceFilterMeters)
                .build()
            locationManager.requestLocationUpdates(
                provider, request, context.mainExecutor, listener,
            )
        } else {
            locationManager.requestLocationUpdates(
                provider,
                options.intervalMs,
                options.distanceFilterMeters,
                listener,
                Looper.getMainLooper(),
            )
        }
    }

    fun stopUpdates(listener: LocationListener) {
        locationManager.removeUpdates(listener)
    }

    fun getCurrentPosition(options: GpsRequestOptions, result: MethodChannel.Result) {
        if (!hasAnyPermission()) {
            result.error("PERMISSION_DENIED", "Location permission not granted", null)
            return
        }
        val provider = selectProvider(options)
        if (provider == null) {
            result.error("SERVICE_DISABLED", "No location provider is enabled", null)
            return
        }
        val request = GpsSingleFixRequest(this, provider, options, result) {
            activeRequests.remove(it)
        }
        activeRequests.add(request)
        request.start()
    }

    /** Most recent cached fix across all enabled providers, or null. */
    fun lastKnownPosition(): Map<String, Any?>? {
        if (!hasAnyPermission()) return null
        return try {
            locationManager.getProviders(true)
                .mapNotNull { locationManager.getLastKnownLocation(it) }
                .maxByOrNull(Location::getTime)
                ?.let(GpsLocationEncoder::encode)
        } catch (error: SecurityException) {
            null
        }
    }

    fun cancelAll() {
        activeRequests.toList().forEach(GpsSingleFixRequest::cancel)
        activeRequests.clear()
    }
}
