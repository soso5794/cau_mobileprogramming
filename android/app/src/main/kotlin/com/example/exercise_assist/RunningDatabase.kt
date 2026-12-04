package com.example.exercise_assist

import android.content.Context
import android.content.ContentValues
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.database.sqlite.SQLiteException
import org.json.JSONArray

internal class RunningDatabase(context: Context) : SQLiteOpenHelper(context, "running_records.db", null, 2) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("""CREATE TABLE runs (
            scope TEXT NOT NULL, id TEXT NOT NULL, origin TEXT NOT NULL, title TEXT NOT NULL,
            start INTEGER NOT NULL, end INTEGER NOT NULL, meters REAL NOT NULL,
            method INTEGER NOT NULL, modified INTEGER NOT NULL, route TEXT NOT NULL,
            PRIMARY KEY(scope, id))""")
        createMeasured(db)
    }
    private fun createMeasured(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE IF NOT EXISTS measured_runs (scope TEXT NOT NULL, part INTEGER NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(scope,part))")
    }
    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) createMeasured(db)
    }
    fun measuredRead(scope: String): String? = readableDatabase.query(
        "measured_runs", arrayOf("payload"), "scope=?", arrayOf(scope), null, null, "part ASC"
    ).use { c ->
        if (!c.moveToFirst()) null else buildString {
            do { append(c.getString(0)) } while (c.moveToNext())
        }
    }
    fun measuredWrite(scope: String, payload: String) {
        val db = writableDatabase
        // Keep each row below CursorWindow limits and roll back all chunks if
        // even one insert fails. A failed checkpoint must preserve its predecessor.
        db.beginTransaction()
        try {
            db.delete("measured_runs", "scope=?", arrayOf(scope))
            var offset = 0
            var part = 0
            while (offset < payload.length) {
                var end = minOf(offset + 65536, payload.length)
                // SQLite encodes each chunk separately. Keep emoji surrogate
                // pairs together rather than corrupting a title at a boundary.
                if (end < payload.length && Character.isHighSurrogate(payload[end - 1])) end--
                val chunk = payload.substring(offset, end)
                val values = ContentValues().apply {
                    put("scope", scope); put("part", part); put("payload", chunk)
                }
                db.insertOrThrow("measured_runs", null, values)
                offset = end
                part++
            }
            db.setTransactionSuccessful()
        } finally { db.endTransaction() }
    }
    fun save(scope: String, r: ImportedRun) {
        val values = ContentValues().apply {
            put("scope", scope); put("id", r.id); put("origin", r.origin); put("title", r.title)
            put("start", r.start); put("end", r.end); put("meters", r.meters)
            put("method", r.method); put("modified", r.modified); put("route", r.routeJson())
        }
        // SQLite replacement is atomic; failed writes leave the previous record intact.
        val result = try {
            writableDatabase.insertWithOnConflict("runs", null, values, SQLiteDatabase.CONFLICT_REPLACE)
        } catch (_: SQLiteException) {
            throw RunningProblem("storage", "기록을 저장하지 못했어요. 저장 공간을 확인하고 다시 시도해주세요.")
        }
        if (result == -1L) throw RunningProblem("storage", "기록을 저장하지 못했어요. 저장 공간을 확인하고 다시 시도해주세요.")
    }
    fun list(scope: String): List<Map<String, Any>> {
        val result = mutableListOf<Map<String, Any>>()
        readableDatabase.query("runs", arrayOf("id", "origin", "title", "start", "end", "meters", "method", "modified"),
            "scope=?", arrayOf(scope), null, null, "start DESC").use { c ->
            while (c.moveToNext()) result.add(read(c, false).map(false))
        }
        return result
    }
    fun detail(scope: String, id: String): Map<String, Any>? = readableDatabase.query(
        "runs", null, "scope=? AND id=?", arrayOf(scope, id), null, null, null
    ).use { c -> if (c.moveToFirst()) read(c, true).map() else null }
    private fun read(c: Cursor, withRoute: Boolean): ImportedRun {
        fun text(k: String) = c.getString(c.getColumnIndexOrThrow(k))
        fun long(k: String) = c.getLong(c.getColumnIndexOrThrow(k))
        val points = mutableListOf<RoutePoint>()
        if (withRoute) {
            val json = JSONArray(text("route"))
            for (i in 0 until json.length()) {
                val p = json.getJSONObject(i)
                points.add(RoutePoint(p.getDouble("lat"), p.getDouble("lng"), p.getLong("time")))
            }
        }
        return ImportedRun(text("id"), text("origin"), text("title"), long("start"), long("end"),
            c.getDouble(c.getColumnIndexOrThrow("meters")), long("method").toInt(), long("modified"), points)
    }
}
