package com.geoatlas.flutter_geoatlas

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.view.Display
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

/**
 * Compass headings from the rotation vector sensor, adjusted to the screen
 * rotation and, when a location is known, to true north.
 */
class GpsCompassStreamHandler(
    private val context: Context,
    private val location: GpsLocationBridge,
) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val displays = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    private val rotationSensor: Sensor? =
        sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    private val rotation = FloatArray(9)
    private val remapped = FloatArray(9)
    private val orientation = FloatArray(3)
    private var sink: EventChannel.EventSink? = null
    private var declination = 0f
    private var trueNorth = false
    private var lastDegrees = Double.NaN

    fun isAvailable(): Boolean = rotationSensor != null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        val sensor = rotationSensor
        if (sensor == null) {
            events.error("UNAVAILABLE", "This device has no compass", null)
            return
        }
        sink = events
        updateDeclination()
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sensors.unregisterListener(this)
        sink = null
        lastDegrees = Double.NaN
    }

    override fun onSensorChanged(event: SensorEvent) {
        val events = sink ?: return
        SensorManager.getRotationMatrixFromVector(rotation, event.values)
        val (axisX, axisY) = when (displayRotation()) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        SensorManager.remapCoordinateSystem(rotation, axisX, axisY, remapped)
        SensorManager.getOrientation(remapped, orientation)
        val azimuth = Math.toDegrees(orientation[0].toDouble()) + declination
        val degrees = ((azimuth % 360) + 360) % 360
        // Only report changes of at least one degree.
        if (!lastDegrees.isNaN() && angularDistance(degrees, lastDegrees) < 1.0) return
        lastDegrees = degrees
        val map = HashMap<String, Any?>()
        map["degrees"] = degrees
        map["isTrueNorth"] = trueNorth
        // values[4] is the estimated accuracy in radians, -1 when unknown.
        if (event.values.size > 4 && event.values[4] >= 0) {
            map["accuracy"] = Math.toDegrees(event.values[4].toDouble())
        }
        events.success(map)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun updateDeclination() {
        val last = location.lastKnownPosition()
        val latitude = last?.get("latitude") as? Double
        val longitude = last?.get("longitude") as? Double
        if (latitude == null || longitude == null) {
            declination = 0f
            trueNorth = false
            return
        }
        val altitude = (last["altitude"] as? Double) ?: 0.0
        declination = GeomagneticField(
            latitude.toFloat(),
            longitude.toFloat(),
            altitude.toFloat(),
            System.currentTimeMillis(),
        ).declination
        trueNorth = true
    }

    private fun displayRotation(): Int =
        displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation ?: Surface.ROTATION_0

    private fun angularDistance(a: Double, b: Double): Double {
        val difference = abs(a - b) % 360
        return if (difference > 180) 360 - difference else difference
    }
}
