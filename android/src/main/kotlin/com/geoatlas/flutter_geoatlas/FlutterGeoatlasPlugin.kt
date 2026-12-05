package com.geoatlas.flutter_geoatlas

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Entry point of flutter_geoatlas on Android. */
class FlutterGeoatlasPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private var context: Context? = null
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var permissionBridge: GpsPermissionBridge? = null
    private var locationBridge: GpsLocationBridge? = null
    private var streamHandler: GpsPositionStreamHandler? = null
    private var compassChannel: EventChannel? = null
    private var compassHandler: GpsCompassStreamHandler? = null
    private var activityBinding: ActivityPluginBinding? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val appContext = binding.applicationContext
        context = appContext
        val location = GpsLocationBridge(appContext)
        locationBridge = location
        permissionBridge = GpsPermissionBridge(appContext)
        val handler = GpsPositionStreamHandler(location)
        streamHandler = handler
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL).also {
            it.setStreamHandler(handler)
        }
        val compass = GpsCompassStreamHandler(appContext, location)
        compassHandler = compass
        compassChannel = EventChannel(binding.binaryMessenger, COMPASS_CHANNEL).also {
            it.setStreamHandler(compass)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        compassChannel?.setStreamHandler(null)
        streamHandler?.stop()
        compassHandler?.stop()
        compassChannel = null
        compassHandler = null
        locationBridge?.cancelAll()
        methodChannel = null
        eventChannel = null
        streamHandler = null
        locationBridge = null
        permissionBridge = null
        context = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val permissions = permissionBridge ?: return
        activityBinding = binding
        permissions.activity = binding.activity
        binding.addRequestPermissionsResultListener(permissions)
    }

    override fun onDetachedFromActivityForConfigChanges() = detachActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() = detachActivity()

    private fun detachActivity() {
        val permissions = permissionBridge
        if (permissions != null) {
            activityBinding?.removeRequestPermissionsResultListener(permissions)
            permissions.activity = null
        }
        activityBinding = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val location = locationBridge
        val permissions = permissionBridge
        if (location == null || permissions == null) {
            result.error("UNAVAILABLE", "Plugin is detached", null)
            return
        }
        when (call.method) {
            "isLocationServiceEnabled" -> result.success(location.isServiceEnabled())
            "checkPermission" -> result.success(permissions.check())
            "requestPermission" -> permissions.request(result)
            "getCurrentPosition" ->
                location.getCurrentPosition(GpsRequestOptions.from(call.arguments), result)
            "getLastKnownPosition" -> result.success(location.lastKnownPosition())
            "getAppIdentifier" -> result.success(context?.packageName)
            // Private app storage that the system does not clear by itself,
            // excluded from Auto Backup (tiles would exceed its quota).
            "getOfflineDirectory" -> result.success(
                context?.noBackupFilesDir?.let {
                    java.io.File(it, "flutter_geoatlas_offline").absolutePath
                },
            )
            "isCompassAvailable" -> result.success(compassHandler?.isAvailable() ?: false)
            "openAppSettings" -> result.success(openSettings(appDetails = true))
            "openLocationSettings" -> result.success(openSettings(appDetails = false))
            else -> result.notImplemented()
        }
    }

    private fun openSettings(appDetails: Boolean): Boolean {
        val ctx = context ?: return false
        val intent = if (appDetails) {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", ctx.packageName, null))
        } else {
            Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            ctx.startActivity(intent)
            true
        } catch (error: ActivityNotFoundException) {
            false
        }
    }

    companion object {
        const val METHOD_CHANNEL = "flutter_geoatlas/methods"
        const val EVENT_CHANNEL = "flutter_geoatlas/gps_updates"
        const val COMPASS_CHANNEL = "flutter_geoatlas/compass"
    }
}
