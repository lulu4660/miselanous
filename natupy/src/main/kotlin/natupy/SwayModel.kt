/*
 * Kotlin port of NatuPy 0.1.0 (https://github.com/mino-minomushi/NatuPy), file src/natupy/model.py.
 * Copyright (c) 2026 るー (@ru__ru__ru__ru). MIT License, see LICENSE.
 */
package natupy

import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.exp
import kotlin.math.expm1
import kotlin.math.max
import kotlin.math.sqrt

const val GRAVITY = 9.80665

/** Support worn. SPORTS is not reliable yet: in running, the model moves too little. */
enum class Condition { NONE, BRA, SPORTS, BIKINI }

enum class Side { LEFT, RIGHT }

/** The 19 surface points: rows from top to bottom, numbers from the inner to the outer side. N3 is the tip. */
enum class BodyPoint { T1, T2, U1, U2, U3, U4, U5, M1, M2, M3, M4, M5, N1, N2, N3, N4, N5, B2, B3 }

/** Metres in the thorax frame: x = body's left, y = up, z = forward. */
data class Vec3(val x: Double, val y: Double, val z: Double) {
    operator fun plus(o: Vec3) = Vec3(x + o.x, y + o.y, z + o.z)
}

/** One vector per [BodyPoint]. [values] holds x, y, z of each point in order. */
class PointSet internal constructor(val values: DoubleArray) {
    operator fun get(p: BodyPoint): Vec3 {
        val i = 3 * p.ordinal
        return Vec3(values[i], values[i + 1], values[i + 2])
    }
}

/** Thrown unless the caller states that the body is an adult. */
class NotAdultException : IllegalArgumentException("This model is for adult bodies only. Pass adult = true to confirm.")

/**
 * Displacement of 19 surface points on one breast of an adult body, driven by the motion of the thorax.
 *
 * Use one instance per side and per motion, from one thread at a time.
 *
 * @param volumeMl volume of one breast in mL: one of [VOLUMES_ML]
 * @param adult must be true. The model describes, and may only be attached to, adult bodies.
 * @param side everything was identified on the left; the right is its exact mirror image
 * @param softness 1 (standard) to 2. Larger = stronger sway
 * @param damping 1 (standard) down to 0.25. Smaller = the sway lasts longer
 */
class SwayModel(
    val volumeMl: Double,
    val condition: Condition,
    adult: Boolean,
    val side: Side = Side.LEFT,
    softness: Double = 1.0,
    damping: Double = 1.0,
) {
    companion object {
        val VOLUMES_ML = listOf(100.0, 200.0, 300.0, 400.0, 534.21, 635.07, 743.54, 859.93, 984.55)
        val SOFTNESS_RANGE = 1.0..2.0
        val DAMPING_RANGE = 0.25..1.0

        /** This volume was identified without velocity and force terms in the readout. */
        private const val REFERENCE_ML = 743.54

        /** The input while standing still. */
        fun atRest() = doubleArrayOf(0.0, -GRAVITY, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    }

    var softness = softness
        private set
    var damping = damping
        private set

    private val c: Coefficients
    private val sign = if (side == Side.LEFT) 1.0 else -1.0
    private var dynamics: Dynamics
    private var history = History()
    private var extra: Readout400Bra?
    private var force = DoubleArray(3)
    private var lastDrive: DoubleArray? = null
    private var lastArm = 0.0

    /** Standing positions of the points. */
    val rest: PointSet

    init {
        if (!adult) throw NotAdultException()
        require(volumeMl in VOLUMES_ML) { "volumeMl must be one of $VOLUMES_ML (one breast): $volumeMl" }
        checkTuning(softness, damping)
        c = Coefficients.load(volumeMl, condition)
        dynamics = Dynamics(c, softness, damping)
        extra = c.extra?.let { Readout400Bra(it) }
        rest = PointSet(DoubleArray(57) { (if (it % 3 == 0) sign else 1.0) * c.points[it / 3].rest[it % 3] })
    }

    private fun checkTuning(softness: Double, damping: Double) {
        require(softness in SOFTNESS_RANGE) { "softness must be within 1 to 2: $softness" }
        require(damping in DAMPING_RANGE) { "damping must be within 0.25 to 1: $damping" }
    }

    /** Change softness and/or damping. This may be done in the middle of a motion. */
    fun tune(softness: Double = this.softness, damping: Double = this.damping) {
        checkTuning(softness, damping)
        this.softness = softness
        this.damping = damping
        dynamics.tune(softness, damping)
    }

    /** Return to standing still. Call this before an unrelated motion. */
    fun reset() {
        dynamics = Dynamics(c, softness, damping)
        history = History()
        extra = c.extra?.let { Readout400Bra(it) }
        force = DoubleArray(3)
        lastDrive = null
    }

    /**
     * Advance by [dt] seconds and return the displacement from standing, in metres.
     *
     * The input is taken as linear between calls. The first call only sets the starting input.
     *
     * @param drive nine numbers in the thorax frame: specific force = gravity - acceleration (m/s²),
     *   angular velocity (rad/s), angular acceleration (rad/s²). Standing still is [atRest].
     * @param arm arm swing, -1 to 1 (see [armSwing])
     */
    fun step(dt: Double, drive: DoubleArray, arm: Double = 0.0): PointSet {
        require(dt > 0 && dt.isFinite() && arm.isFinite() && drive.size == 9 && drive.all { it.isFinite() }) {
            "step() needs dt > 0 and nine finite drive values"
        }
        require(abs(arm) <= 1.00001) { "arm must be within -1 to 1: $arm" }
        val d = drive.copyOf()
        var p = arm
        if (side == Side.RIGHT) {
            for (i in intArrayOf(0, 4, 5, 7, 8)) d[i] = -d[i]
            p = -p
        }
        lastDrive?.let { d0 ->
            dynamics.step(dt, d0, d, lastArm, p)
            if (volumeMl != REFERENCE_ML) force = lag(force, forceAtRest(d0), forceAtRest(d), dt, 0.015)
        }
        lastDrive = d
        lastArm = p
        var out = read(p)
        extra?.let { out = it.step(dt, d, p, dynamics.z, dynamics.v, out) }
        val h = history.step(dt, d, p)
        val cap = c.historyCapMm
        for (i in out.indices) {
            out[i] += 0.001 * dot(c.historyWeights[i], h).coerceIn(-cap, cap)
            if (i % 3 == 0) out[i] *= sign
        }
        return PointSet(out)
    }

    /** Add a displacement returned by [step] to the standing shape. */
    fun positions(displacement: PointSet) = PointSet(DoubleArray(57) { rest.values[it] + displacement.values[it] })

    private fun forceAtRest(d: DoubleArray): DoubleArray {
        val r = c.center
        val w = d.copyOfRange(3, 6)
        val euler = cross(d.copyOfRange(6, 9), r)
        val centrifugal = cross(w, cross(w, r))
        return DoubleArray(3) { d[it] - euler[it] - centrifugal[it] + if (it == 1) GRAVITY else 0.0 }
    }

    private fun read(p: Double): DoubleArray {
        val z = dynamics.z
        val bent = DoubleArray(DOF) { z[it] / sqrt(1 + sq(z[it] / c.bendLimit)) }
        val f = DoubleArray(if (volumeMl != REFERENCE_ML) 31 else 21)
        var n = 0
        for (t in z) f[n++] = t
        f[n++] = p
        for (i in 0 until DOF) for (j in i until DOF) f[n++] = bent[i] * bent[j]
        if (volumeMl != REFERENCE_ML) {
            f[n++] = p * abs(p)
            f[n++] = p * p
            for (t in dynamics.v) f[n++] = t / sqrt(1 + sq(t / 0.9))
            for (t in force) f[n++] = t / sqrt(1 + sq(t / 23))
        }
        val out = DoubleArray(57)
        for ((k, point) in c.points.withIndex()) {
            val d = DoubleArray(3) { dot(f, point.weights[it]) }
            val size = sqrt(dot(d, d))
            val cap = point.limit
            // Smooth safety limit, never more than 1.5 * cap.
            val scale = if (size > cap) (cap + 0.5 * cap * (1 - exp(-(size - cap) / (0.5 * cap)))) / size else 1.0
            for (i in 0..2) out[3 * k + i] = d[i] * scale
        }
        return out
    }
}

private const val DOF = 5
private const val MAX_STEP = 0.002 // s, longest integration step

private fun sq(x: Double) = x * x

private fun dot(a: DoubleArray, b: DoubleArray): Double {
    require(a.size == b.size) { "length mismatch: ${a.size} and ${b.size}" }
    var s = 0.0
    for (i in a.indices) s += a[i] * b[i]
    return s
}

private fun cross(a: DoubleArray, b: DoubleArray) =
    doubleArrayOf(a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

/** Smooth limiter: x for small x, ±1 for large x. */
private fun saturate(x: Double) = x / sqrt(1.0 + x * x)

/** Smooth max(x, 0) with corner width w. */
private fun hinge(x: Double, w: Double) = 0.5 * (x + sqrt(x * x + w * w))

private fun hingeSlope(x: Double, w: Double) = 0.5 * (1.0 + x / sqrt(x * x + w * w))

/** First-order lag, exact for an input that is linear from u0 to u1 during dt. */
private fun lag(y: DoubleArray, u0: DoubleArray, u1: DoubleArray, dt: Double, tau: Double): DoubleArray {
    val q = dt / tau
    val e = exp(-q)
    val m = -expm1(-q) / q
    return DoubleArray(y.size) { e * y[it] + (m - e) * u0[it] + (1.0 - m) * u1[it] }
}

/** Five coupled oscillators with twelve one-sided straps, stepped semi-implicitly. */
private class Dynamics(private val c: Coefficients, softness: Double, damping: Double) {
    private class Strap(val direction: DoubleArray, val slack: Double, val damping: Double, val preload: Double)

    private lateinit var stiffness: Array<DoubleArray>
    private lateinit var damping: Array<DoubleArray>
    private lateinit var straps: List<Strap>
    var z = DoubleArray(DOF)
        private set
    var v = DoubleArray(DOF)
        private set

    init {
        tune(softness, damping)
    }

    /** Divide the stiffness of tissue and straps by softness, and scale all damping. */
    fun tune(softness: Double, damping: Double) {
        val k = 1 / sqrt(softness)
        stiffness = Array(DOF) { i -> DoubleArray(DOF) { c.stiffness[i][it] / softness } }
        this.damping = Array(DOF) { i -> DoubleArray(DOF) { c.damping[i][it] * damping } }
        straps = c.straps.map { s ->
            Strap(DoubleArray(DOF) { s.direction[it] * k }, s.slack, s.damping * damping, hinge(-s.slack, c.corner))
        }
    }

    fun step(dt: Double, drive0: DoubleArray, drive1: DoubleArray, arm0: Double, arm1: Double) {
        val n = max(1, ceil(dt / MAX_STEP - 1e-9).toInt())
        for (i in 0 until n) {
            val q = (i + 0.5) / n
            substep(dt / n, DoubleArray(9) { drive0[it] + (drive1[it] - drive0[it]) * q }, arm0 + (arm1 - arm0) * q)
        }
    }

    private fun substep(h: Double, drive: DoubleArray, arm: Double) {
        val w = drive.copyOfRange(3, 6)
        val a = drive.copyOfRange(6, 9)
        // Specific force at the moving centre of the tissue; zero when standing still.
        val r = c.center.copyOf()
        val rv = DoubleArray(3)
        for (k in 0 until DOF) for (i in 0..2) {
            r[i] += c.force[k][i] * z[k]
            rv[i] += c.force[k][i] * v[k]
        }
        val euler = cross(a, r)
        val centrifugal = cross(w, cross(w, r))
        val coriolis = cross(w, rv)
        val u = DoubleArray(3) { drive[it] - euler[it] - centrifugal[it] - 2 * coriolis[it] }
        u[1] += GRAVITY
        val ww = doubleArrayOf(w[0] * w[0], w[1] * w[1], w[2] * w[2], w[0] * w[1], w[1] * w[2], w[0] * w[2])
        val g = DoubleArray(DOF) { k ->
            c.arm[k] * arm + dot(c.spinSquared[k], ww) + dot(c.force[k], u) + dot(c.spin[k], a) - dot(stiffness[k], z)
        }
        val m = Array(DOF) { k -> DoubleArray(DOF) { (if (k == it) 1.0 else 0.0) + h * damping[k][it] } }
        for (s in straps) {
            val stretch = dot(s.direction, z) - s.slack
            val tension = hinge(stretch, c.corner) - s.preload
            val hd = h * s.damping * hingeSlope(stretch, c.corner)
            for (k in 0 until DOF) {
                g[k] -= s.direction[k] * tension
                for (j in 0 until DOF) m[k][j] += hd * s.direction[k] * s.direction[j]
            }
        }
        val size = sqrt(dot(z, z))
        if (size > c.stopRadius) {
            for (k in 0 until DOF) g[k] -= c.stopStiffness * (size - c.stopRadius) / size * z[k]
        }
        v = solve(m, DoubleArray(DOF) { v[it] + h * g[it] })
        z = DoubleArray(DOF) { z[it] + h * v[it] }
    }

    /** Gaussian elimination without pivoting (m is positive definite). Overwrites its arguments. */
    private fun solve(m: Array<DoubleArray>, y: DoubleArray): DoubleArray {
        val n = y.size
        for (k in 0 until n) for (j in k + 1 until n) {
            val q = m[j][k] / m[k][k]
            for (i in k until n) m[j][i] -= q * m[k][i]
            y[j] -= q * y[k]
        }
        for (k in n - 1 downTo 0) {
            for (j in k + 1 until n) y[k] -= m[k][j] * y[j]
            y[k] /= m[k][k]
        }
        return y
    }
}

/** 49 input features passed through three single lags and one triple lag: 196 values. */
private class History {
    private companion object {
        val LAGS = doubleArrayOf(0.018, 0.075, 0.24)
        const val CASCADE = 0.030
    }

    private var last: DoubleArray? = null
    private var single = emptyArray<DoubleArray>()
    private var triple = emptyArray<DoubleArray>()

    private fun features(d: DoubleArray, p: Double): DoubleArray {
        val a = saturate(d[0] / 5)
        val b = saturate((d[1] + GRAVITY) / 5)
        val c = saturate(d[2] / 5)
        val u = saturate(d[3] / 2.5)
        val v = saturate(d[4] / 2.5)
        val w = saturate(d[5] / 2.5)
        val x = saturate(d[6] / 25)
        val y = saturate(d[7] / 25)
        val z = saturate(d[8] / 25)
        return doubleArrayOf(
            a, b, c, p, p * abs(p), p * p, b * abs(b), a * a, c * c, b * p, u, v, w, x, y, z,
            v * v, v * w, u * v, u * u, w * w, y * y, y * v, v * p, y * p, u * p, w * p,
            v * a, v * b, v * c, y * a, y * b, y * c, abs(v) * v, abs(y) * y, y * z, v * z, y * w, x * v,
            v * v * v, v * v * y, y * y * v, b * b, b * c, a * c, a * b, p * a, p * c, p * y * y,
        )
    }

    fun step(dt: Double, d: DoubleArray, p: Double): DoubleArray {
        val f = features(d, p)
        val previous = last
        if (previous == null) {
            single = Array(3) { f }
            triple = Array(3) { f }
        } else {
            single = Array(3) { lag(single[it], previous, f, dt, LAGS[it]) }
            var before: DoubleArray = previous
            var now = f
            triple = Array(3) {
                val stage = triple[it]
                now = lag(stage, before, now, dt, CASCADE)
                before = stage
                now
            }
        }
        last = f
        return single[0] + single[1] + single[2] + triple[2]
    }
}

/** Extra output terms that exist only for 400 mL with a bra (identified in an earlier stage). */
private class Readout400Bra(private val c: Coefficients.Extra) {
    private companion object {
        const val ENERGY_LAG = 0.13
    }

    private var lastX: DoubleArray? = null
    private var lastEnergy = 0.0
    private var energy = 0.0
    private var lags = emptyArray<DoubleArray>()

    fun step(dt: Double, d: DoubleArray, p: Double, z: DoubleArray, v: DoubleArray, xyz: DoubleArray): DoubleArray {
        val x = doubleArrayOf(p, d[0], d[1] + GRAVITY, d[2], d[6] * 0.1, d[7] * 0.1, d[8] * 0.1)
        var e = c.armWeight * p * p
        for (i in 1..6) e += x[i] * x[i]
        val before = lastX
        if (before == null) {
            energy = e
            lags = Array(3) { x }
        } else {
            energy = lag(doubleArrayOf(energy), doubleArrayOf(lastEnergy), doubleArrayOf(e), dt, ENERGY_LAG)[0]
            lags = Array(3) { lag(lags[it], before, x, dt, c.tau[it]) }
        }
        lastX = x
        lastEnergy = e
        val q = energy
        val (la, lb, lc) = lags
        val fast = listOf(la, lb).flatMap { it.drop(1) }

        // 1. Arm swing and slow inputs, faded out for vigorous motion.
        val gate = 1 / (1 + max(0.0, q) / sq(c.level))
        val arm = listOf(la[0], lb[0], lc[0], p - la[0])
        val f = (arm + lags.map { it[0] * abs(it[0]) } + lags.map { sq(it[0]) } +
            arm.map { gate * it } + fast.map { gate * it * 0.1 }).toDoubleArray()
        val out = DoubleArray(xyz.size) { xyz[it] + 0.001 * dot(f, c.memoryWeights[it]) }
        // 2. For gentle motion the vertical response becomes a scaled copy of the base model.
        val weight = 1 / (1 + sq(max(0.0, q) / sq(c.verticalLevel)))
        for ((i, slope) in c.vertical.withIndex()) {
            val k = 3 * i + 1
            out[k] += weight * ((1 + slope) * xyz[k] - out[k])
        }
        // 3. State-dependent terms.
        val s = (z.map { saturate(it / 0.009) } + v.map { saturate(it / 0.28) } +
            listOf(p, la[0], lb[0], lc[0], abs(p) * p, p * p) + fast.map { 0.1 * it }).toDoubleArray()
        val ratio = 1 - c.soften / (1 + sq(q / 16))
        for (i in out.indices) {
            out[i] += 0.001 * dot(c.stateWeights[i], s)
            if (i % 3 == 1) out[i] *= ratio
        }
        return out
    }
}
