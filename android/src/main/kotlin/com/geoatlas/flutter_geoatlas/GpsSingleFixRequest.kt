package com.geoatlas.flutter_geoatlas

import android.location.Location
import android.location.LocationListener
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

/** One getCurrentPosition call: waits for the first fix or the timeout. */
class GpsSingleFixRequest(
    private val bridge: GpsLocationBridge,
    private val provider: String,
    private val options: GpsRequestOptions,
    private val result: MethodChannel.Result,
    private val onFinished: (GpsSingleFixRequest) -> Unit,
) : LocationListener {
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { finishWithError("TIMEOUT", "No location fix in time") }
    private var finished = false

    fun start() {
        try {
            bridge.startUpdates(provider, options, this)
            handler.postDelayed(timeout, options.timeoutMs)
        } catch (error: SecurityException) {
            finishWithError("PERMISSION_DENIED", "Location permission not granted")
        } catch (error: IllegalArgumentException) {
            finishWithError("SERVICE_DISABLED", "Location provider unavailable")
        }
    }

    fun cancel() = finishWithError("CANCELLED", "Plugin detached")

    override fun onLocationChanged(location: Location) {
        if (finish()) result.success(GpsLocationEncoder.encode(location))
    }

    override fun onProviderDisabled(provider: String) {
        finishWithError("SERVICE_DISABLED", "Location was turned off")
    }

    override fun onProviderEnabled(provider: String) {}

    // Required below API 30, where LocationListener has no default methods.
    @Deprecated("Deprecated in Android API 29")
    @Suppress("DEPRECATION")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    private fun finishWithError(code: String, message: String) {
        if (finish()) result.error(code, message, null)
    }

    /** Stops listening. Returns false when already finished. */
    private fun finish(): Boolean {
        if (finished) return false
        finished = true
        handler.removeCallbacks(timeout)
        bridge.stopUpdates(this)
        onFinished(this)
        return true
    }
}
