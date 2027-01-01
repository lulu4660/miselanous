package natupy

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

private const val DT = 1.0 / 120

/** The made-up motion used by the original tests. */
private fun synthetic(t: Double): Pair<DoubleArray, Double> {
    fun s(hz: Double, phase: Double = 0.0) = sin(2 * PI * hz * t + phase)
    val ramp = min(1.0, t / 0.3).let { it * it }
    val d = doubleArrayOf(
        3 * s(1.4), 9 * s(2.8, 0.4), 4 * s(2.8, 1.1), 0.8 * s(2.8), 2.2 * s(1.4, 0.7), 0.7 * s(1.4, 2.0),
        14 * s(2.8, 1.6), 19 * s(1.4, 2.2), 6 * s(1.4, 3.5),
    )
    for (i in d.indices) d[i] *= ramp
    d[1] -= 9.80665
    return d to ramp * 0.9 * s(1.4, 0.2)
}

private fun yaw(a: Double) = arrayOf(
    doubleArrayOf(cos(a), 0.0, sin(a)), doubleArrayOf(0.0, 1.0, 0.0), doubleArrayOf(-sin(a), 0.0, cos(a)),
)

class SwayModelTest {
    private val cases = SwayModel.VOLUMES_ML.flatMap { v -> Condition.entries.map { v to it } }

    private fun resource(name: String) =
        Json.parse(checkNotNull(javaClass.getResourceAsStream("/$name")).use { String(it.readBytes()) }).asMap()

    private fun SwayModel.at(i: Int): PointSet = synthetic(i * DT).let { (d, p) -> step(DT, d, p) }

    /** golden.json comes from the original research code, extra.json from NatuPy 0.1.0 in Python. Both in mm. */
    private fun compare(file: String, tune: Boolean, make: (Double, Condition) -> SwayModel) {
        val golden = resource(file)
        var worst = 0.0
        for ((volume, condition) in cases) {
            val name = (if (volume % 1.0 == 0.0) "${volume.toInt()}" else "$volume") + "_" + condition.name.lowercase()
            val expected = golden.matrix(name)
            val model = make(volume, condition)
            var row = 0
            for (i in 0 until 160) {
                if (tune && i == 80) model.tune(softness = 1.2, damping = 0.9)
                val moved = model.at(i)
                if (i % 20 == 19) {
                    for (k in 0 until 57) worst = maxOf(worst, abs(1000 * moved.values[k] - expected[row][k]))
                    row++
                }
            }
            assertEquals(8, expected.size)
        }
        println("$file: largest difference $worst mm")
        assertTrue("largest difference $worst mm", worst < 1e-6)
    }

    @Test fun matchesTheOriginalImplementation() =
        compare("golden.json", false) { v, c -> SwayModel(v, c, adult = true) }

    @Test fun matchesPythonOnTheRightWithTuning() =
        compare("extra.json", true) { v, c -> SwayModel(v, c, true, Side.RIGHT, softness = 1.7, damping = 0.4) }

    @Test fun drivesMatchPython() {
        val n = 48
        val rows = driveFromPoses(
            List(n) { val a = 2 * PI * it / n; Vec3(0.01 * sin(a), 1.19 + 0.04 * cos(a), 0.02 * sin(2 * a)) },
            List(n) { yaw(0.3 * sin(2 * PI * it / n)) }, 120.0, loop = true,
        )
        val expected = resource("extra.json").matrix("drives")
        assertEquals(n, expected.size)
        for (i in 0 until n) assertArrayEquals(expected[i], rows[i], 1e-7)
    }

    @Test fun standingStillDoesNotMove() {
        for ((v, c) in cases) {
            val model = SwayModel(v, c, adult = true)
            repeat(29) { model.step(1.0 / 60, SwayModel.atRest()) }
            assertTrue(model.step(1.0 / 60, SwayModel.atRest()).values.all { abs(it) < 1e-9 })
        }
    }

    @Test fun violentInputStaysBounded() {
        for ((v, c) in cases) {
            val model = SwayModel(v, c, adult = true, softness = 2.0, damping = 0.25)
            for (i in 0 until 120) {
                val s = if (i / 6 % 2 == 1) 1.0 else -1.0
                val d = doubleArrayOf(60 * s, -9.8 + 80 * s, 60 * s, 12 * s, 12.0, -12 * s, 300 * s, 300.0, 300 * s)
                assertTrue(model.step(1.0 / 60, d, s).values.all { it.isFinite() && abs(it) < 0.3 })
            }
        }
    }

    @Test fun resetRepeatsTheSameMotion() {
        val model = SwayModel(200.0, Condition.BRA, adult = true)
        val first = List(40) { model.at(it).values }
        model.reset()
        for (i in 0 until 40) assertArrayEquals(first[i], model.at(i).values, 0.0)
    }

    @Test fun rejectsBadInput() {
        assertThrows(NotAdultException::class.java) { SwayModel(400.0, Condition.NONE, adult = false) }
        val bad = IllegalArgumentException::class.java
        assertThrows(bad) { SwayModel(500.0, Condition.NONE, adult = true) }
        assertThrows(bad) { SwayModel(400.0, Condition.NONE, adult = true, softness = 2.1) }
        assertThrows(bad) { SwayModel(400.0, Condition.NONE, adult = true, damping = Double.NaN) }
        val model = SwayModel(400.0, Condition.NONE, adult = true)
        assertThrows(bad) { model.step(0.0, SwayModel.atRest()) }
        assertThrows(bad) { model.step(0.01, DoubleArray(8)) }
        assertThrows(bad) { model.step(0.01, DoubleArray(9) { Double.NaN }) }
        assertThrows(bad) { model.step(0.01, SwayModel.atRest(), 1.5) }
    }

    @Test fun blendMeetsTheModelsAndStaysBetweenThem() {
        val exact = SwayBlend(400.0, Condition.BRA, adult = true)
        val model = SwayModel(400.0, Condition.BRA, adult = true)
        for (i in 0 until 60) synthetic(i * DT).let { (d, p) ->
            assertArrayEquals(model.step(DT, d, p).values, exact.step(DT, d, p).values, 0.0)
        }
        val low = SwayModel(300.0, Condition.NONE, adult = true)
        val high = SwayModel(400.0, Condition.NONE, adult = true)
        val middle = SwayBlend(325.0, Condition.NONE, adult = true)
        for (i in 0 until 60) synthetic(i * DT).let { (d, p) ->
            val a = low.step(DT, d, p).values
            val b = high.step(DT, d, p).values
            assertArrayEquals(DoubleArray(57) { 0.75 * a[it] + 0.25 * b[it] }, middle.step(DT, d, p).values, 1e-12)
        }
        assertThrows(IllegalArgumentException::class.java) { SwayBlend(1000.0, Condition.NONE, adult = true) }
        assertThrows(NotAdultException::class.java) { SwayBlend(325.0, Condition.NONE, adult = false) }
    }

    @Test fun armSwingIsLimited() {
        assertEquals(1.0, armSwing(31.0, -31.0), 0.0)
        assertEquals(-1.0, armSwing(-90.0, 90.0), 0.0)
        assertEquals(0.0, armSwing(5.0, 5.0), 0.0)
    }
}
