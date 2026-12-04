package com.geoatlas.flutter_geoatlas

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Checks and requests ACCESS_FINE_LOCATION / ACCESS_COARSE_LOCATION using
 * the platform APIs directly (no AndroidX).
 */
class GpsPermissionBridge(private val context: Context) :
    PluginRegistry.RequestPermissionsResultListener {

    /** Current activity, needed to show the dialog. Null in the background. */
    var activity: Activity? = null

    private var pendingResult: MethodChannel.Result? = null
    private val preferences =
        context.getSharedPreferences("flutter_geoatlas", Context.MODE_PRIVATE)

    fun hasAnyPermission(): Boolean = isGranted(FINE) || isGranted(COARSE)

    fun hasFinePermission(): Boolean = isGranted(FINE)

    /** "granted", "grantedApproximate", "denied" or "deniedForever". */
    fun check(): String {
        if (isGranted(FINE)) return "granted"
        if (isGranted(COARSE)) return "grantedApproximate"
        val current = activity ?: return "denied"
        val askedBefore = preferences.getBoolean(KEY_ASKED, false)
        // After a denial Android shows a rationale; once it stops doing so,
        // the dialog will no longer appear ("don't ask again").
        val blocked = askedBefore &&
            !current.shouldShowRequestPermissionRationale(FINE) &&
            !current.shouldShowRequestPermissionRationale(COARSE)
        return if (blocked) "deniedForever" else "denied"
    }

    fun request(result: MethodChannel.Result) {
        if (isGranted(FINE)) {
            result.success("granted")
            return
        }
        val current = activity
        if (current == null) {
            result.error("NO_ACTIVITY", "Location permission needs a foreground activity", null)
            return
        }
        if (pendingResult != null) {
            result.error("ALREADY_REQUESTING", "A permission request is already showing", null)
            return
        }
        pendingResult = result
        preferences.edit().putBoolean(KEY_ASKED, true).apply()
        // Always asked, even when check() says deniedForever: if the system
        // still shows the dialog the user gets it, otherwise it returns at once.
        current.requestPermissions(arrayOf(FINE, COARSE), REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val pending = pendingResult ?: return true
        pendingResult = null
        pending.success(check())
        return true
    }

    private fun isGranted(permission: String): Boolean =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    companion object {
        private const val FINE = Manifest.permission.ACCESS_FINE_LOCATION
        private const val COARSE = Manifest.permission.ACCESS_COARSE_LOCATION
        private const val KEY_ASKED = "location_permission_asked"
        private const val REQUEST_CODE = 0x6E0A
    }
}
