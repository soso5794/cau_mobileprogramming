package com.example.exercise_assist

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class RunningDatabaseTest {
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
