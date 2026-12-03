package com.example.exercise_assist

import org.json.JSONArray
import org.json.JSONObject

internal class RunningProblem(val code: String, override val message: String) : Exception(message)

internal data class RoutePoint(val lat: Double, val lng: Double, val time: Long) {
    fun map(): Map<String, Any> = mapOf("lat" to lat, "lng" to lng, "time" to time)
}
internal data class DistanceSample(val start: Long, val end: Long, val meters: Double)
internal object RunningValidation {
    fun distance(start: Long, end: Long, samples: List<DistanceSample>): Double? {
        if (end <= start || samples.isEmpty()) return null
        var previousEnd = start
        var total = 0.0
        for (s in samples.sortedBy { it.start }) {
            // Do not prorate daily totals or double-count overlapping samples.
            if (s.start < start || s.end > end || s.end <= s.start || s.start < previousEnd ||
                !s.meters.isFinite() || s.meters < 0) return null
            previousEnd = s.end
            total += s.meters
        }
        return total.takeIf { it.isFinite() && it > 0 }
    }
    fun route(start: Long, end: Long, points: List<RoutePoint>): Boolean {
        if (end <= start || points.size < 2) return false
        var previous: Long? = null
        for (p in points) {
            if (!p.lat.isFinite() || !p.lng.isFinite() || p.lat !in -90.0..90.0 || p.lng !in -180.0..180.0 ||
                p.time < start || p.time > end || previous?.let { p.time <= it } == true) return false
            previous = p.time
        }
        return points.any { it.lat != points[0].lat || it.lng != points[0].lng }
    }
}

internal data class ImportedRun(
    val id: String, val origin: String, val title: String,
    val start: Long, val end: Long, val meters: Double, val method: Int,
    val modified: Long, val route: List<RoutePoint> = emptyList()
) {
    fun map(withRoute: Boolean = true): Map<String, Any> = mapOf(
        "id" to id, "origin" to origin, "title" to title, "start" to start,
        "end" to end, "meters" to meters, "method" to method, "modified" to modified,
        "route" to if (withRoute) route.map { it.map() } else emptyList<Map<String, Any>>()
    )
    fun routeJson() = JSONArray(route.map { JSONObject(it.map()) }).toString()
}
