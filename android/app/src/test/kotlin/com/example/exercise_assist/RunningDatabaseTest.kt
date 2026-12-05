package com.example.exercise_assist

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import android.database.sqlite.SQLiteDatabase

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class RunningDatabaseTest {
    @Test fun measuredChunksAreAtomicAndIsolatedAcrossReopen() {
        val context = RuntimeEnvironment.getApplication()
        context.deleteDatabase("running_records.db")
        val original = "x".repeat(65535) + "🏃" + "경로".repeat(1100000)
        var db = RunningDatabase(context)
        try {
            db.measuredWrite("local:a", original)
            assertEquals(original, db.measuredRead("local:a"))
            assertNull(db.measuredRead("server:a"))
            assertNull(db.measuredRead("local:b"))
            db.writableDatabase.execSQL("CREATE TRIGGER reject_part BEFORE INSERT ON measured_runs WHEN NEW.part=1 BEGIN SELECT RAISE(ABORT, 'disk full'); END")
            try {
                db.measuredWrite("local:a", "변경".repeat(100000))
                fail("must reject the second chunk")
            } catch (_: android.database.sqlite.SQLiteException) { }
            assertEquals(original, db.measuredRead("local:a"))
        } finally { db.close() }
        db = RunningDatabase(context)
        try { assertEquals(original, db.measuredRead("local:a")) }
        finally { db.close(); context.deleteDatabase("running_records.db") }
    }

    @Test fun versionOneUpgradePreservesImportedRunsAndAddsMeasurements() {
        val context = RuntimeEnvironment.getApplication()
        context.deleteDatabase("running_records.db")
        val path = context.getDatabasePath("running_records.db")
        path.parentFile!!.mkdirs()
        val old = SQLiteDatabase.openOrCreateDatabase(path, null)
        old.execSQL("CREATE TABLE runs (scope TEXT NOT NULL, id TEXT NOT NULL, origin TEXT NOT NULL, title TEXT NOT NULL, start INTEGER NOT NULL, end INTEGER NOT NULL, meters REAL NOT NULL, method INTEGER NOT NULL, modified INTEGER NOT NULL, route TEXT NOT NULL, PRIMARY KEY(scope,id))")
        old.execSQL("INSERT INTO runs VALUES ('local:a','old','provider','러닝',100,400,5000,1,10,'[]')")
        old.version = 1
        old.close()
        val db = RunningDatabase(context)
        try {
            assertEquals("old", db.list("local:a").single()["id"])
            db.measuredWrite("local:a", "new measurement")
            assertEquals("new measurement", db.measuredRead("local:a"))
            assertEquals("old", db.list("local:a").single()["id"])
        } finally { db.close(); context.deleteDatabase("running_records.db") }
    }
    @Test fun upsertPersistsAcrossReopenAndIsolatesAccountsAndModes() {
        val context = RuntimeEnvironment.getApplication()
        context.deleteDatabase("running_records.db")
        val run = ImportedRun("run", "provider", "러닝", 100, 400, 5000.0, 1, 10,
            listOf(RoutePoint(37.5,127.0,100), RoutePoint(37.51,127.01,300)))
        var db = RunningDatabase(context)
        try {
            db.save("local:a",run)
            db.save("local:a",run.copy(meters=5100.0, modified=20))
            assertEquals(1,db.list("local:a").size)
            assertTrue(db.list("local:b").isEmpty())
            assertTrue(db.list("server:a").isEmpty())
            db.writableDatabase.execSQL("CREATE TRIGGER reject_bad BEFORE INSERT ON runs WHEN NEW.title='reject' BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END")
            try {
                db.save("local:a",run.copy(title="reject", meters=9999.0))
                fail("write must fail")
            } catch (_: RunningProblem) { }
            assertEquals(5100.0, db.detail("local:a","run")!!["meters"])
        } finally { db.close() }
        db = RunningDatabase(context)
        try {
            val loaded = db.detail("local:a","run")!!
            assertEquals(5100.0,loaded["meters"])
            assertEquals(2,(loaded["route"] as List<*>).size)
            assertNull(db.detail("local:b","run"))
        } finally { db.close() }
        context.deleteDatabase("running_records.db")
    }
}
