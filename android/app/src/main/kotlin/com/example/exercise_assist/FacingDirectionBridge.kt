package com.example.exercise_assist

import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

internal class FacingDirectionBridge(
    private val activity: FlutterFragmentActivity, messenger: BinaryMessenger
) : EventChannel.StreamHandler, SensorEventListener {
    private val channel = EventChannel(messenger, "exercise_assist/facing_direction")
    private val status = MethodChannel(messenger, "exercise_assist/facing_direction_status")
    private val sensors = activity.getSystemService(SensorManager::class.java)
    private var sink: EventChannel.EventSink? = null
    private var gravity: FloatArray? = null
    private var magnetic: FloatArray? = null
    private var declination = 0.0

    init {
        channel.setStreamHandler(this)
        status.setMethodCallHandler { call, reply ->
            if (call.method == "available") reply.success(
                sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null ||
                (sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null &&
                    sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null))
            else reply.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        stop()
        sink = events
        val args = arguments as? Map<*, *>
        val lat = (args?.get("latitude") as? Number)?.toDouble()
        val lng = (args?.get("longitude") as? Number)?.toDouble()
        declination = if (lat != null && lng != null && lat.isFinite() && lng.isFinite() &&
            lat in -90.0..90.0 && lng in -180.0..180.0) {
            GeomagneticField(lat.toFloat(), lng.toFloat(), 0f, System.currentTimeMillis()).declination.toDouble()
        } else 0.0
        val rotation = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rotation != null && sensors.registerListener(this, rotation, SensorManager.SENSOR_DELAY_UI)) return
        val accelerometer = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        val magnetometer = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (accelerometer == null || magnetometer == null ||
            !sensors.registerListener(this, accelerometer, SensorManager.SENSOR_DELAY_UI) ||
            !sensors.registerListener(this, magnetometer, SensorManager.SENSOR_DELAY_UI)) {
            sensors.unregisterListener(this)
            events.success(null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        val events = sink ?: return
        val rotation = FloatArray(9)
        when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                if (event.accuracy == SensorManager.SENSOR_STATUS_UNRELIABLE) {
                    events.success(null); return
                }
                SensorManager.getRotationMatrixFromVector(rotation, event.values)
            }
            Sensor.TYPE_ACCELEROMETER, Sensor.TYPE_MAGNETIC_FIELD -> {
                if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) gravity = event.values.clone()
                else {
                    if (event.accuracy == SensorManager.SENSOR_STATUS_UNRELIABLE) {
                        magnetic = null; events.success(null); return
                    }
                    magnetic = event.values.clone()
                }
                val g = gravity ?: return
                val m = magnetic ?: return
                if (!SensorManager.getRotationMatrix(rotation, null, g, m)) {
                    events.success(null); return
                }
            }
            else -> return
        }
        val displayRotation = activity.windowManager.defaultDisplay.rotation
        val bearing = screenBearing(rotation, displayRotation, declination)
        events.success(bearing)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        if (accuracy == SensorManager.SENSOR_STATUS_UNRELIABLE &&
            sensor?.type != Sensor.TYPE_ACCELEROMETER) sink?.success(null)
    }

    override fun onCancel(arguments: Any?) { stop() }
    private fun stop() {
        sensors.unregisterListener(this)
        sink = null; gravity = null; magnetic = null
    }
    fun close() { stop(); channel.setStreamHandler(null); status.setMethodCallHandler(null) }

    companion object {
        // Orient the bearing to the top edge of the current screen, including landscape.
        internal fun screenBearing(rotation: FloatArray, displayRotation: Int, declination: Double): Double? {
            val (x, y) = when (displayRotation) {
                Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
            }
            val adjusted = FloatArray(9)
            if (!SensorManager.remapCoordinateSystem(rotation, x, y, adjusted)) return null
            // A screen edge pointing straight up has no reliable ground bearing.
            if (adjusted[1] * adjusted[1] + adjusted[4] * adjusted[4] < .01f) return null
            val azimuth = SensorManager.getOrientation(adjusted, FloatArray(3))[0].toDouble()
            if (!azimuth.isFinite()) return null
            return ((Math.toDegrees(azimuth) + declination) % 360 + 360) % 360
        }
    }
}
