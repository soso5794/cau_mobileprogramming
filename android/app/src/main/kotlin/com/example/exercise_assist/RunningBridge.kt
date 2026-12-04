package com.example.exercise_assist

import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.contracts.ExerciseRouteRequestContract
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseRoute
import androidx.health.connect.client.records.ExerciseRouteResult
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.metadata.DataOrigin
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import java.time.Instant
import java.time.Duration

internal class RunningBridge(private val activity: FlutterFragmentActivity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "exercise_assist/running_records")
    private val jobs = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val database = RunningDatabase(activity)
    private val guard = Any()
    private var activeScope: String? = null
    private var generation = 0L
    private val reads = setOf(HealthPermission.getReadPermission(ExerciseSessionRecord::class),
        HealthPermission.getReadPermission(DistanceRecord::class))
    private var permissionReply: MethodChannel.Result? = null
    private data class Pending(val scope: String, val generation: Long, val session: ExerciseSessionRecord, val reply: MethodChannel.Result)
    private var pending: Pending? = null
    private var importing = false
    private val permissions = activity.registerForActivityResult(PermissionController.createRequestPermissionResultContract()) { granted ->
        permissionReply?.success(granted.containsAll(reads)); permissionReply = null
    }
    private val routes = activity.registerForActivityResult(ExerciseRouteRequestContract()) { route ->
        val p = pending
        pending = null
        if (p != null) launch(p.reply, storage = true) {
            try {
                if (route == null) throw RunningProblem("route_denied", "GPS 경로 접근을 허용하지 않아 저장하지 않았어요. 기록을 다시 선택해 시도할 수 있어요.")
                saveImported(p.scope, p.generation, p.session, route)
                null
            } finally { importing = false }
        }
    }
    init {
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "activate" -> {
                    synchronized(guard) { activeScope = call.argument<String>("scope"); generation++ }
                    reply.success(null)
                }
                "availability" -> reply.success(when (HealthConnectClient.getSdkStatus(activity)) {
                    HealthConnectClient.SDK_AVAILABLE -> "available"
                    HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update"
                    else -> "unsupported"
                })
                "permissions" -> {
                    if (permissionReply != null) reply.error("busy", "권한 요청을 진행 중이에요.", null)
                    else launch(reply) {
                        requireAvailable()
                        if (client().permissionController.getGrantedPermissions().containsAll(reads)) true
                        else { permissionReply = reply; permissions.launch(reads); DeferredReply }
                    }
                }
                "settings" -> {
                    try {
                        val intent = if (HealthConnectClient.getSdkStatus(activity) == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED)
                            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata"))
                        else Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
                        activity.startActivity(intent); reply.success(null)
                    } catch (_: Exception) { reply.error("settings", "설정을 열지 못했어요. 기기 설정에서 Health Connect를 검색해주세요.", null) }
                }
                "candidates" -> launch(reply) {
                    val token = synchronized(guard) { generation }
                    requirePermissions()
                    val now = Instant.now()
                    val sessions = sessions(now.minus(Duration.ofDays(30)), now)
                    val found = mutableListOf<Map<String, Any>>()
                    for (s in sessions.sortedByDescending { it.startTime }) {
                        if (eligible(s) && s.exerciseRouteResult !is ExerciseRouteResult.NoData) {
                            val run = summary(s, sessions)
                            if (run != null) found.add(run.map(false))
                        }
                    }
                    synchronized(guard) { if (token != generation) throw changed() }
                    found
                }
                "import" -> {
                    if (importing) reply.error("busy", "다른 기록을 가져오는 중이에요.", null)
                    else {
                        importing = true
                        launch(reply, storage = true) {
                            try {
                                val owner = call.argument<String>("scope") ?: throw changed()
                                val id = call.argument<String>("id") ?: throw RunningProblem("invalid", "기록을 다시 선택해주세요.")
                                val token = synchronized(guard) { checkScope(owner); generation }
                                requirePermissions()
                                val session = client().readRecord(ExerciseSessionRecord::class, id).record
                                if (!eligible(session)) throw RunningProblem("invalid", "수동 입력이거나 유효하지 않은 러닝 기록이에요.")
                                when (val result = session.exerciseRouteResult) {
                                    is ExerciseRouteResult.Data -> { saveImported(owner, token, session, result.exerciseRoute); importing = false; null }
                                    is ExerciseRouteResult.ConsentRequired -> {
                                        synchronized(guard) { checkScope(owner, token) }
                                        pending = Pending(owner, token, session, reply)
                                        routes.launch(id)
                                        DeferredReply
                                    }
                                    else -> throw RunningProblem("no_route", "이 기록에는 가져올 수 있는 GPS 경로가 없어요.")
                                }
                            } catch (e: Exception) { importing = false; pending = null; throw e }
                        }
                    }
                }
                "measuredRead", "measuredWrite" -> launch(reply, storage = true) {
                    val owner = call.argument<String>("scope") ?: throw changed()
                    withContext(Dispatchers.IO) { synchronized(guard) {
                        checkScope(owner)
                        if (call.method == "measuredRead") database.measuredRead(owner)
                        else {
                            val payload = call.argument<String>("payload")
                                ?: throw RunningProblem("invalid", "측정 기록이 올바르지 않아요.")
                            database.measuredWrite(owner, payload)
                            null
                        }
                    } }
                }
                "list", "detail" -> launch(reply, storage = true) {
                    val owner = call.argument<String>("scope") ?: throw changed()
                    withContext(Dispatchers.IO) {
                        synchronized(guard) {
                            checkScope(owner)
                            if (call.method == "list") database.list(owner)
                            else database.detail(owner, call.argument<String>("id") ?: "")
                        }
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }
    private object DeferredReply
    private fun launch(reply: MethodChannel.Result, storage: Boolean = false, block: suspend () -> Any?) {
        jobs.launch {
            try { val result = block(); if (result !== DeferredReply) reply.success(result) }
            catch (e: CancellationException) { reply.error("cancelled", "작업이 중단되었어요. 다시 시도해주세요.", null); throw e }
            catch (e: RunningProblem) { reply.error(e.code, e.message, null) }
            catch (_: SecurityException) { reply.error("permission", "기록 읽기 권한이 없어요. Health Connect 설정에서 허용해주세요.", null) }
            catch (_: Exception) { reply.error(if (storage) "storage" else "read",
                if (storage) "기록을 읽거나 저장하지 못했어요. 저장 공간과 권한을 확인하고 다시 시도해주세요."
                else "운동 기록을 읽지 못했어요. Health Connect 설정과 동기화를 확인하고 다시 시도해주세요.", null) }
        }
    }
    private fun changed() = RunningProblem("account_changed", "계정이 바뀌었어요. 러닝 기록을 다시 열어주세요.")
    private fun checkScope(owner: String, token: Long? = null) {
        if (owner.isEmpty() || activeScope != owner || (token != null && token != generation)) throw changed()
    }
    private fun client() = HealthConnectClient.getOrCreate(activity)
    private fun requireAvailable() {
        if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE)
            throw RunningProblem("update", "Health Connect를 설치하거나 업데이트해주세요.")
    }
    private suspend fun requirePermissions() {
        requireAvailable()
        if (!client().permissionController.getGrantedPermissions().containsAll(reads))
            throw RunningProblem("permission", "운동과 거리 읽기 권한을 허용해주세요.")
    }
    private fun eligible(s: ExerciseSessionRecord): Boolean =
        s.exerciseType == ExerciseSessionRecord.EXERCISE_TYPE_RUNNING && s.endTime > s.startTime &&
            s.endTime <= Instant.now() && s.startTime >= Instant.now().minus(Duration.ofDays(30)) &&
            s.metadata.recordingMethod in setOf(Metadata.RECORDING_METHOD_AUTOMATICALLY_RECORDED, Metadata.RECORDING_METHOD_ACTIVELY_RECORDED)

    private suspend fun sessions(start: Instant, end: Instant): List<ExerciseSessionRecord> {
        val all = mutableListOf<ExerciseSessionRecord>()
        var token: String? = null
        val seen = mutableSetOf<String>()
        do {
            val response = client().readRecords(ReadRecordsRequest(ExerciseSessionRecord::class,
                timeRangeFilter = TimeRangeFilter.between(start, end), pageToken = token))
            all.addAll(response.records)
            token = response.pageToken?.takeIf { it.isNotEmpty() }
            if (token != null && !seen.add(token)) throw RunningProblem("read", "기록 조회를 완료하지 못했어요. 다시 시도해주세요.")
        } while (token != null)
        return all
    }
    private suspend fun summary(s: ExerciseSessionRecord, nearby: List<ExerciseSessionRecord>): ImportedRun? {
        // A shared time window cannot safely attribute the distance to one workout.
        if (nearby.any { it.metadata.id != s.metadata.id && it.metadata.dataOrigin == s.metadata.dataOrigin &&
                it.startTime < s.endTime && it.endTime > s.startTime }) return null
        val distances = mutableListOf<DistanceSample>()
        var token: String? = null
        val seen = mutableSetOf<String>()
        do {
            val response = client().readRecords(ReadRecordsRequest(DistanceRecord::class,
                timeRangeFilter = TimeRangeFilter.between(s.startTime, s.endTime),
                dataOriginFilter = setOf(DataOrigin(s.metadata.dataOrigin.packageName)), pageToken = token))
            for (d in response.records) {
                if (d.metadata.recordingMethod !in setOf(Metadata.RECORDING_METHOD_ACTIVELY_RECORDED, Metadata.RECORDING_METHOD_AUTOMATICALLY_RECORDED)) return null
                distances.add(DistanceSample(d.startTime.toEpochMilli(), d.endTime.toEpochMilli(), d.distance.inMeters))
            }
            token = response.pageToken?.takeIf { it.isNotEmpty() }
            if (token != null && !seen.add(token)) throw RunningProblem("read", "거리 조회를 완료하지 못했어요. 다시 시도해주세요.")
        } while (token != null)
        val meters = RunningValidation.distance(s.startTime.toEpochMilli(), s.endTime.toEpochMilli(), distances) ?: return null
        return ImportedRun(s.metadata.id, s.metadata.dataOrigin.packageName, s.title?.take(200) ?: "러닝",
            s.startTime.toEpochMilli(), s.endTime.toEpochMilli(), meters, s.metadata.recordingMethod, s.metadata.lastModifiedTime.toEpochMilli())
    }
    private suspend fun saveImported(owner: String, token: Long, original: ExerciseSessionRecord, route: ExerciseRoute) {
        requirePermissions()
        val latest = client().readRecord(ExerciseSessionRecord::class, original.metadata.id).record
        if (!eligible(latest) || latest.metadata.lastModifiedTime != original.metadata.lastModifiedTime)
            throw RunningProblem("changed", "원본 기록이 변경되었어요. 다시 조회한 뒤 선택해주세요.")
        val base = summary(latest, sessions(latest.startTime, latest.endTime))
            ?: throw RunningProblem("distance", "거리 정보가 없거나 다른 운동과 겹쳐 이 기록을 가져올 수 없어요.")
        val points = route.route.map { RoutePoint(it.latitude, it.longitude, it.time.toEpochMilli()) }
        if (!RunningValidation.route(base.start, base.end, points))
            throw RunningProblem("no_route", "유효한 GPS 경로가 부족해 이 기록을 저장하지 않았어요.")
        withContext(Dispatchers.IO) { synchronized(guard) {
            checkScope(owner, token)
            database.save(owner, base.copy(route = points))
        } }
    }
    fun close() {
        synchronized(guard) { activeScope = null; generation++ }
        channel.setMethodCallHandler(null)
        permissionReply?.error("cancelled", "권한 요청이 중단되었어요. 다시 시도해주세요.", null)
        pending?.reply?.error("cancelled", "경로 요청이 중단되었어요. 다시 시도해주세요.", null)
        pending = null; permissionReply = null
        jobs.cancel()
        database.close()
    }
}
