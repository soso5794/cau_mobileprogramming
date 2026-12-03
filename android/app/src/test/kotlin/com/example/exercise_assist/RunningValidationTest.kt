package com.example.exercise_assist

import org.junit.Assert.*
import org.junit.Test

class RunningValidationTest {
    @Test fun distanceRejectsDailyTotalsOverlapAndBadNumbers() {
        assertEquals(5000.0, RunningValidation.distance(100, 400,
            listOf(DistanceSample(100, 200, 2000.0), DistanceSample(200, 400, 3000.0)))!!, 0.001)
        assertNull(RunningValidation.distance(100, 400, listOf(DistanceSample(0, 500, 5000.0))))
        assertNull(RunningValidation.distance(100, 400,
            listOf(DistanceSample(100, 250, 1000.0), DistanceSample(200, 400, 1000.0))))
        for (meters in listOf(-1.0, Double.NaN, Double.POSITIVE_INFINITY, 0.0))
            assertNull(RunningValidation.distance(100, 400, listOf(DistanceSample(100, 400, meters))))
    }
    @Test fun routeRequiresMovementAndValidIncreasingSamplesWithinSession() {
        val first = RoutePoint(37.5,127.0,100)
        val last = RoutePoint(37.51,127.01,300)
        assertTrue(RunningValidation.route(100,400,listOf(first,last)))
        assertFalse(RunningValidation.route(100,400,emptyList()))
        assertFalse(RunningValidation.route(100,400,listOf(first)))
        assertFalse(RunningValidation.route(100,400,listOf(first,first)))
        assertFalse(RunningValidation.route(100,400,listOf(last,first)))
        assertFalse(RunningValidation.route(100,400,listOf(first,last.copy(time=500))))
        assertFalse(RunningValidation.route(100,400,listOf(first,last.copy(lat=91.0))))
        assertFalse(RunningValidation.route(100,400,listOf(first,last.copy(lng=Double.NaN))))
        assertFalse(RunningValidation.route(100,400,listOf(first,first.copy(time=300))))
    }
}
