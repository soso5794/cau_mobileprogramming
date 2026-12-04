package com.example.exercise_assist

import android.view.Surface
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class FacingDirectionBridgeTest {
    private val north = floatArrayOf(1f, 0f, 0f, 0f, 1f, 0f, 0f, 0f, 1f)

    @Test fun screenRotationAndDeclinationAreApplied() {
        assertEquals(0.0, FacingDirectionBridge.screenBearing(north, Surface.ROTATION_0, 0.0)!!, .01)
        assertEquals(90.0, FacingDirectionBridge.screenBearing(north, Surface.ROTATION_90, 0.0)!!, .01)
        assertEquals(180.0, FacingDirectionBridge.screenBearing(north, Surface.ROTATION_180, 0.0)!!, .01)
        assertEquals(270.0, FacingDirectionBridge.screenBearing(north, Surface.ROTATION_270, 0.0)!!, .01)
        assertEquals(352.0, FacingDirectionBridge.screenBearing(north, Surface.ROTATION_0, -8.0)!!, .01)
    }

    @Test fun stationaryPhoneCanChangeBearingWithoutGPS() {
        val east = floatArrayOf(0f, 1f, 0f, -1f, 0f, 0f, 0f, 0f, 1f)
        assertEquals(90.0, FacingDirectionBridge.screenBearing(east, Surface.ROTATION_0, 0.0)!!, .01)
        assertNull(FacingDirectionBridge.screenBearing(FloatArray(9) { Float.NaN }, Surface.ROTATION_0, 0.0))
        val vertical = floatArrayOf(1f, 0f, 0f, 0f, 0f, -1f, 0f, 1f, 0f)
        assertNull(FacingDirectionBridge.screenBearing(vertical, Surface.ROTATION_0, 0.0))
    }
}
