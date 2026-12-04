package com.geoatlas.flutter_geoatlas

import android.location.Location
import android.location.LocationListener
import android.os.Bundle
import io.flutter.plugin.common.EventChannel

/** Continuous updates for the Dart stream. One active stream at a time. */
class GpsPositionStreamHandler(private val bridge: GpsLocationBridge) :
    EventChannel.StreamHandler, LocationListener {
    private var sink: EventChannel.EventSink? = null
    private var provider: String? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        sink = events
        if (!bridge.hasAnyPermission()) {
            events.error("PERMISSION_DENIED", "Location permission not granted", null)
            return
        }
        val options = GpsRequestOptions.from(arguments)
        val selected = bridge.selectProvider(options)
        if (selected == null) {
            events.error("SERVICE_DISABLED", "No location provider is enabled", null)
            return
        }
        try {
            bridge.startUpdates(selected, options, this)
            provider = selected
        } catch (error: SecurityException) {
            events.error("PERMISSION_DENIED", "Location permission not granted", null)
        } catch (error: IllegalArgumentException) {
            events.error("SERVICE_DISABLED", "Location provider unavailable", null)
        }
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        if (provider != null) bridge.stopUpdates(this)
        provider = null
        sink = null
    }

    override fun onLocationChanged(location: Location) {
        sink?.success(GpsLocationEncoder.encode(location))
    }

    // Updates resume by themselves when the provider is enabled again.
    override fun onProviderDisabled(provider: String) {
        if (provider == this.provider) {
            sink?.error("SERVICE_DISABLED", "Location was turned off", null)
        }
    }

    override fun onProviderEnabled(provider: String) {}

    // Required below API 30, where LocationListener has no default methods.
    @Deprecated("Deprecated in Android API 29")
    @Suppress("DEPRECATION")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
}
