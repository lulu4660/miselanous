package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import natupy.PointSet

/**
 * A dressed adult mannequin bust whose chest passes through the 19 standing points of each side and
 * follows their displacement. Between the points the surface is a smooth (Gaussian) interpolation.
 *
 * Frame of the model, in metres: x = body's left, y = up, z = forward.
 */
class Bust(rests: List<PointSet>) {
    companion object {
        const val AROUND = 160
        const val ROWS = 150
        private const val TORSO = AROUND * ROWS
        private const val ARM_AROUND = 36
        private const val ARM_ROWS = 50
        const val VERTICES = TORSO + 2 * ARM_ROWS * ARM_AROUND
        private const val BARE = 1f
        /** Position, normal, displacement in metres, hollowness (0 = open, 1 = deep fold). */
        const val STRIDE = 8
        private const val ARC = 0.11 // m per radian, to measure distances on the unrolled torso
        private const val WIDTH = 0.034 // m, reach of each point
        private const val SMOOTHING = 0.03
        private const val CONTROLS = 38
        private val REACHES = intArrayOf(2, 6)

        /** Height, half width, depth to the front, depth to the back. */
        private val PROFILE = arrayOf(
            doubleArrayOf(-0.42, 0.172, 0.100, 0.120),
            doubleArrayOf(-0.33, 0.160, 0.096, 0.108),
            doubleArrayOf(-0.26, 0.136, 0.088, 0.090),
            doubleArrayOf(-0.19, 0.122, 0.084, 0.082),
            doubleArrayOf(-0.09, 0.134, 0.084, 0.092),
            doubleArrayOf(0.00, 0.143, 0.082, 0.099),
            doubleArrayOf(0.08, 0.151, 0.073, 0.102),
            doubleArrayOf(0.13, 0.143, 0.064, 0.098),
            doubleArrayOf(0.165, 0.122, 0.055, 0.086),
            doubleArrayOf(0.190, 0.096, 0.048, 0.074),
            doubleArrayOf(0.208, 0.074, 0.044, 0.065),
            doubleArrayOf(0.235, 0.060, 0.043, 0.056),
            doubleArrayOf(0.290, 0.056, 0.044, 0.052),
            doubleArrayOf(0.360, 0.056, 0.046, 0.054),
        )

        /** Two triangles per cell, as unsigned shorts. */
        fun indices(): ShortArray {
            val out = ShortArray(((ROWS - 1) * AROUND + 2 * (ARM_ROWS - 1) * ARM_AROUND) * 6)
            var n = 0
            for (r in 0 until ROWS - 1) for (k in 0 until AROUND) {
                val a = r * AROUND + k
                val b = r * AROUND + (k + 1) % AROUND
                for (i in intArrayOf(a, b, a + AROUND, b, b + AROUND, a + AROUND)) out[n++] = i.toShort()
            }
            for (side in 0..1) for (r in 0 until ARM_ROWS - 1) for (k in 0 until ARM_AROUND) {
                val first = TORSO + (side * ARM_ROWS + r) * ARM_AROUND
                val a = first + k
                val b = first + (k + 1) % ARM_AROUND
                // Rows go down and the right arm is mirrored, so the winding differs between the sides.
                val p = if (side == 0) b else a
                val q = if (side == 0) a else b
                for (i in intArrayOf(p, q, p + ARM_AROUND, q, q + ARM_AROUND, p + ARM_AROUND)) out[n++] = i.toShort()
            }
            return out
        }

        /** Catmull-Rom interpolation of the profile at knot position t. */
        private fun profile(t: Double): DoubleArray {
            val i = t.toInt().coerceIn(0, PROFILE.size - 2)
            val u = t - i
            val p = PROFILE[max(0, i - 1)]
            val q = PROFILE[i]
            val r = PROFILE[i + 1]
            val s = PROFILE[minOf(PROFILE.size - 1, i + 2)]
            return DoubleArray(4) {
                0.5 * (2 * q[it] + (r[it] - p[it]) * u + (2 * p[it] - 5 * q[it] + 4 * r[it] - s[it]) * u * u +
                    (3 * q[it] - p[it] - 3 * r[it] + s[it]) * u * u * u)
            }
        }

        /** Distance from the axis to the bare torso in direction [angle] (0 = forward, + = body's left). */
        private fun radius(p: DoubleArray, angle: Double): Double {
            val depth = if (cos(angle) >= 0) p[2] else p[3]
            val n = 2.3
            return ((abs(sin(angle)) / p[1]).pow(n) + (abs(cos(angle)) / depth).pow(n)).pow(-1 / n) + relief(angle, p[0])
        }

        private fun bump(x: Double, width: Double) = exp(-x * x / (2 * width * width))

        /** Collarbones, notch of the neck, shoulder blades and spine: a few millimetres each. */
        private fun relief(angle: Double, y: Double): Double {
            val a = abs(angle)
            val collar = 0.0075 * bump(y - (0.158 + 0.020 * (a / 1.2)), 0.0065) * bump(a - 0.62, 0.34)
            val above = -0.0045 * bump(y - (0.180 + 0.014 * (a / 1.2)), 0.008) * bump(a - 0.75, 0.28)
            val notch = -0.007 * bump(y - 0.172, 0.010) * bump(a, 0.13)
            val neck = 0.0035 * bump(a - 0.45 - 2.5 * (y - 0.2), 0.14) * bump(y - 0.235, 0.03)
            val blade = 0.007 * bump(y - 0.085, 0.045) * bump(PI - a - 0.85, 0.28)
            val spine = -0.008 * bump(PI - a, 0.13) * bump(y + 0.03, 0.14)
            return collar + above + notch + neck + blade + spine
        }

        private fun kernel(ds: Double, dy: Double) = exp(-(ds * ds + dy * dy) / (2 * WIDTH * WIDTH))
    }

    /** Standing positions, three numbers per vertex. The arms are marked by y = [BARE], outside the top. */
    val rest = FloatArray(VERTICES * 3)
    private val moving: IntArray
    private val influence: Array<FloatArray>
    private val still = FloatArray(VERTICES * STRIDE)
    private val shaded: IntArray
    private val contact = FloatArray(VERTICES)

    /** Arc length on the unrolled torso, height, and distance in front of the bare torso of one control point. */
    private class Control(val s: Double, val y: Double, val bulge: Double)

    /** Shape of one breast: a dome with a soft upper slope, a full lower half and a fold underneath. */
    private class Dome(val s: Double, val y: Double, val below: Double) {
        fun at(ps: Double, py: Double): Double {
            val dx = (ps - s) * if (s > 0) 1 else -1 // + = outwards
            val dy = py - y
            val far = sqrt(dx * dx + dy * dy)
            if (far < 1e-9) return 1.0
            val up = smooth(-0.35, 1.0, dy / far)
            val down = smooth(0.1, 1.0, -dy / far)
            val width = if (dx > 0) 0.082 else 0.076
            val tall = below + (0.135 - below) * smooth(-0.3, 0.5, dy / far)
            val u = 1 - (dx / width).pow(2) - (dy / tall).pow(2)
            val soft = 0.5 * (u + sqrt(u * u + 0.0025))
            return soft.pow(0.90 + 0.50 * up - 0.18 * down)
        }

        private fun smooth(a: Double, b: Double, x: Double): Double {
            val t = ((x - a) / (b - a)).coerceIn(0.0, 1.0)
            return t * t * (3 - 2 * t)
        }
    }

    init {
        val controls = ArrayList<Control>()
        for (set in rests) for (i in 0 until 19) {
            val (px, py, pz) = List(3) { set.values[3 * i + it] }
            val angle = atan2(px, pz)
            controls += Control(angle * ARC, py, sqrt(px * px + pz * pz) - radius(at(py), angle))
        }
        check(controls.size == CONTROLS)
        // The dome sits on the tip; its height is the one that fits the points best.
        val fold = controls.minOf { it.y } - 0.020
        val domes = listOf(0, 19).map { side ->
            val tip = controls[side + 14]
            val y = tip.y + 0.006
            Dome(tip.s, y, y - fold)
        }
        fun dome(s: Double, y: Double) = domes.maxOf { it.at(s, y) }
        val fit = controls.sumOf { it.bulge * dome(it.s, it.y) } / controls.sumOf { dome(it.s, it.y).pow(2) }

        // Anchors keep the surroundings still: along the fold, above the chest and on the sides.
        for (k in -7..7) for (h in listOf(fold - 0.012, 0.145)) controls += Control(k * 0.027, h, 0.0)
        for (side in listOf(-1, 1)) for (k in 0..4) controls += Control(side * 0.205, -0.06 + 0.04 * k, 0.0)
        val n = controls.size
        val inverse = invert(Array(n) { i ->
            DoubleArray(n) { j ->
                kernel(controls[i].s - controls[j].s, controls[i].y - controls[j].y) + if (i == j) SMOOTHING else 0.0
            }
        })
        // What the dome leaves over at the points is spread smoothly around them.
        val left = DoubleArray(n) { if (it < CONTROLS) controls[it].let { c -> c.bulge - fit * dome(c.s, c.y) } else 0.0 }

        val rows = rows(fold)
        val movingList = ArrayList<Int>()
        val influenceList = ArrayList<FloatArray>()
        val near = DoubleArray(n)
        for (r in 0 until ROWS) for (k in 0 until AROUND) {
            val angle = 2 * PI * k / AROUND - PI
            val p = rows[r]
            var out = radius(p, angle) + fit * dome(angle * ARC, p[0])
            val v = r * AROUND + k
            for (j in 0 until n) near[j] = kernel(angle * ARC - controls[j].s, p[0] - controls[j].y)
            if (near.max() > 1e-3) {
                val w = DoubleArray(n) { i -> (0 until n).sumOf { j -> near[j] * inverse[j][i] } }
                for (i in 0 until n) out += w[i] * left[i]
                // Nothing moves below the fold.
                val free = ((p[0] - fold + 0.012) / 0.022).coerceIn(0.0, 1.0)
                if (free > 0) {
                    movingList += v
                    influenceList += FloatArray(CONTROLS) { (w[it] * free * free * (3 - 2 * free)).toFloat() }
                }
            }
            rest[3 * v] = (out * sin(angle)).toFloat()
            rest[3 * v + 1] = p[0].toFloat()
            rest[3 * v + 2] = (out * cos(angle)).toFloat()
        }
        moving = movingList.toIntArray()
        influence = influenceList.toTypedArray()

        for (v in 0 until TORSO) for (i in 0..2) still[v * STRIDE + i] = rest[3 * v + i]
        arms()
        // Soft shadow where arm and trunk come close.
        for (v in 0 until TORSO) {
            val x = abs(rest[3 * v].toDouble())
            val gap = Arm.distance(x, rest[3 * v + 1].toDouble(), rest[3 * v + 2].toDouble())
            if (rest[3 * v + 1] < 0.13) contact[v] = (0.6 * exp(-max(0.0, gap) / 0.016)).toFloat()
        }
        val everything = IntArray(TORSO) { it }
        shade(everything, still)
        // Only vertices close to a moving one need new normals and shadows.
        val touched = BooleanArray(TORSO)
        for (m in moving) for (dr in -6..6 step 2) for (dk in -6..6 step 2) {
            val r = m / AROUND + dr
            if (r in 0 until ROWS) touched[r * AROUND + (m % AROUND + dk + AROUND) % AROUND] = true
        }
        shaded = everything.filter { touched[it] }.toIntArray()
    }

    /** Upper arm along the trunk, for the left side; the right one is mirrored. */
    private object Arm {
        private val LINE = arrayOf( // x, y, z, radius
            doubleArrayOf(0.088, 0.160, -0.014, 0.014),
            doubleArrayOf(0.130, 0.140, -0.014, 0.036),
            doubleArrayOf(0.155, 0.098, -0.014, 0.0455),
            doubleArrayOf(0.168, 0.040, -0.015, 0.043),
            doubleArrayOf(0.180, -0.060, -0.016, 0.039),
            doubleArrayOf(0.191, -0.160, -0.014, 0.034),
            doubleArrayOf(0.201, -0.260, -0.004, 0.035),
            doubleArrayOf(0.210, -0.440, 0.020, 0.030),
        )
        val TOP = LINE.first()[1]
        val BOTTOM = LINE.last()[1]

        /** Smooth curve through the line above (monotone in y, so it can be looked up by height). */
        fun at(y: Double): DoubleArray {
            val i = (0 until LINE.size - 2).firstOrNull { y > LINE[it + 1][1] } ?: (LINE.size - 2)
            val p = LINE[i]
            val q = LINE[i + 1]
            val h = q[1] - p[1]
            val t = ((y - p[1]) / h).coerceIn(0.0, 1.0)
            return DoubleArray(4) { c ->
                val m = slope(i, c) * h
                val n = slope(i + 1, c) * h
                (2 * t * t * t - 3 * t * t + 1) * p[c] + (t * t * t - 2 * t * t + t) * m +
                    (3 * t * t - 2 * t * t * t) * q[c] + (t * t * t - t * t) * n
            }
        }

        private fun slope(i: Int, c: Int): Double {
            val a = LINE[max(0, i - 1)]
            val b = LINE[minOf(LINE.size - 1, i + 1)]
            return (b[c] - a[c]) / (b[1] - a[1])
        }

        fun distance(x: Double, y: Double, z: Double): Double {
            val a = at(y)
            return sqrt((x - a[0]).pow(2) + (z - a[2]).pow(2)) - a[3]
        }
    }

    private fun arms() {
        for (side in 0..1) for (r in 0 until ARM_ROWS) for (k in 0 until ARM_AROUND) {
            val v = TORSO + (side * ARM_ROWS + r) * ARM_AROUND + k
            // The first rows close the shoulder with a half ball, the others follow the arm.
            val cap = 12
            val lift = if (r < cap) PI / 2 * (1 - r / cap.toDouble()) else 0.0
            val y = if (r < cap) Arm.TOP else Arm.TOP + (Arm.BOTTOM - Arm.TOP) * (r - cap) / (ARM_ROWS - 1 - cap)
            val a = Arm.at(y)
            val turn = 2 * PI * k / ARM_AROUND
            val flat = a[3] * cos(lift)
            val x = a[0] + flat * sin(turn)
            val z = a[2] + 1.08 * flat * cos(turn)
            val sign = if (side == 0) 1f else -1f
            val o = v * STRIDE
            still[o] = sign * x.toFloat()
            still[o + 1] = (y + 0.85 * a[3] * sin(lift)).toFloat()
            still[o + 2] = z.toFloat()
            still[o + 3] = sign * (sin(turn) * cos(lift)).toFloat()
            val b = Arm.at(y - 0.004)
            val lean = -((a[3] - b[3]) + sin(turn) * (a[0] - b[0]) + cos(turn) * (a[2] - b[2])) / 0.004
            still[o + 4] = (sin(lift) + lean * cos(lift)).toFloat()
            still[o + 5] = (cos(turn) * cos(lift)).toFloat()
            // The side facing the trunk gets less light.
            val inner = max(0.0, -sin(turn)) * ((0.13 - y) / 0.05).coerceIn(0.0, 1.0)
            still[o + 7] = (0.7 * inner).toFloat()
            rest[3 * v + 1] = BARE
        }
    }

    private var started = false

    /** Write all vertices ([STRIDE] numbers each) for the displacement of the left and right side. */
    fun fill(displacement: List<PointSet>, out: FloatArray) {
        if (!started) {
            still.copyInto(out)
            started = true
        }
        val d = FloatArray(3 * CONTROLS) { displacement[it / 57].values[it % 57].toFloat() }
        for (m in moving.indices) {
            val w = influence[m]
            var x = 0f
            var y = 0f
            var z = 0f
            for (i in 0 until CONTROLS) {
                x += w[i] * d[3 * i]
                y += w[i] * d[3 * i + 1]
                z += w[i] * d[3 * i + 2]
            }
            val o = moving[m] * STRIDE
            out[o] = still[o] + x
            out[o + 1] = still[o + 1] + y
            out[o + 2] = still[o + 2] + z
            out[o + 6] = sqrt(x * x + y * y + z * z)
        }
        shade(shaded, out)
    }

    /** Normals, and how far the surroundings stand in front of the surface at about 1 and 3 cm. */
    private fun shade(which: IntArray, out: FloatArray) {
        for (v in which) {
            val r = v / AROUND
            val k = v % AROUND
            val right = (r * AROUND + (k + 1) % AROUND) * STRIDE
            val left = (r * AROUND + (k + AROUND - 1) % AROUND) * STRIDE
            val up = (minOf(r + 1, ROWS - 1) * AROUND + k) * STRIDE
            val down = (max(r - 1, 0) * AROUND + k) * STRIDE
            val ax = out[right] - out[left]
            val ay = out[right + 1] - out[left + 1]
            val az = out[right + 2] - out[left + 2]
            val bx = out[up] - out[down]
            val by = out[up + 1] - out[down + 1]
            val bz = out[up + 2] - out[down + 2]
            val nx = ay * bz - az * by
            val ny = az * bx - ax * bz
            val nz = ax * by - ay * bx
            val size = sqrt(nx * nx + ny * ny + nz * nz).coerceAtLeast(1e-12f)
            val o = v * STRIDE
            out[o + 3] = nx / size
            out[o + 4] = ny / size
            out[o + 5] = nz / size
            var hollow = 0f
            for (reach in REACHES) {
                var sum = 0f
                for (n in 0..3) {
                    val row = (r + if (n == 0) reach else if (n == 1) -reach else 0).coerceIn(0, ROWS - 1)
                    val column = (k + AROUND + if (n == 2) reach else if (n == 3) -reach else 0) % AROUND
                    val q = (row * AROUND + column) * STRIDE
                    sum += (out[q] - out[o]) * out[o + 3] + (out[q + 1] - out[o + 1]) * out[o + 4] +
                        (out[q + 2] - out[o + 2]) * out[o + 5]
                }
                hollow += sum / (4 * reach * 0.005f)
            }
            out[o + 7] = (1.6f * hollow + contact[v]).coerceIn(0f, 1f)
        }
    }

    private fun at(y: Double): DoubleArray {
        var low = 0.0
        var high = PROFILE.size - 1.0
        repeat(40) { val t = (low + high) / 2; if (profile(t)[0] < y) low = t else high = t }
        return profile(low)
    }

    /** Rows at equal distances along the outline, closer together around the fold. */
    private fun rows(fold: Double): List<DoubleArray> {
        val fine = List(4001) { profile(it * (PROFILE.size - 1) / 4000.0) }
        val length = DoubleArray(fine.size)
        for (i in 1 until fine.size) {
            val a = fine[i - 1]
            val b = fine[i]
            val dense = 1 + 1.6 * bump(b[0] - fold - 0.008, 0.022)
            length[i] = length[i - 1] + dense * sqrt((b[0] - a[0]).pow(2) + (b[1] - a[1]).pow(2))
        }
        var i = 0
        return List(ROWS) { r ->
            val target = length.last() * r / (ROWS - 1)
            while (i < fine.size - 1 && length[i] < target) i++
            fine[i]
        }
    }

    private fun invert(a: Array<DoubleArray>): Array<DoubleArray> {
        val n = a.size
        val b = Array(n) { i -> DoubleArray(n) { if (i == it) 1.0 else 0.0 } }
        for (k in 0 until n) {
            val p = a[k][k] // the matrix is positive definite: no pivoting needed
            for (j in 0 until n) { a[k][j] /= p; b[k][j] /= p }
            for (i in 0 until n) if (i != k) {
                val q = a[i][k]
                if (q != 0.0) for (j in 0 until n) { a[i][j] -= q * a[k][j]; b[i][j] -= q * b[k][j] }
            }
        }
        return b
    }
}
