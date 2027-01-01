package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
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
        const val ROWS = 110
        /** Position, normal, displacement in metres, hollowness (0 = open, 1 = deep fold). */
        const val STRIDE = 8
        private const val ARC = 0.11 // m per radian, to measure distances on the unrolled torso
        private const val WIDTH = 0.034 // m, reach of each point
        private const val SMOOTHING = 0.03
        private const val CONTROLS = 38
        private val REACHES = intArrayOf(2, 6)

        /** Height, half width, depth to the front, depth to the back. */
        private val PROFILE = arrayOf(
            doubleArrayOf(-0.27, 0.132, 0.088, 0.088),
            doubleArrayOf(-0.19, 0.122, 0.084, 0.082),
            doubleArrayOf(-0.09, 0.134, 0.084, 0.092),
            doubleArrayOf(0.00, 0.143, 0.082, 0.099),
            doubleArrayOf(0.08, 0.151, 0.073, 0.102),
            doubleArrayOf(0.13, 0.160, 0.064, 0.098),
            doubleArrayOf(0.165, 0.156, 0.055, 0.088),
            doubleArrayOf(0.190, 0.125, 0.048, 0.076),
            doubleArrayOf(0.208, 0.085, 0.044, 0.066),
            doubleArrayOf(0.235, 0.060, 0.043, 0.056),
            doubleArrayOf(0.300, 0.056, 0.044, 0.052),
        )

        /** Two triangles per cell, as unsigned shorts. */
        fun indices(): ShortArray {
            val out = ShortArray((ROWS - 1) * AROUND * 6)
            var n = 0
            for (r in 0 until ROWS - 1) for (k in 0 until AROUND) {
                val a = r * AROUND + k
                val b = r * AROUND + (k + 1) % AROUND
                for (i in intArrayOf(a, b, a + AROUND, b, b + AROUND, a + AROUND)) out[n++] = i.toShort()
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

    /** Standing positions, three numbers per vertex. */
    val rest = FloatArray(AROUND * ROWS * 3)
    private val moving: IntArray
    private val influence: Array<FloatArray>

    init {
        // Control points on the unrolled torso, then anchors that keep the surroundings still.
        val s = ArrayList<Double>()
        val y = ArrayList<Double>()
        val bulge = ArrayList<Double>()
        for (set in rests) for (i in 0 until 19) {
            val (px, py, pz) = List(3) { set.values[3 * i + it] }
            val angle = kotlin.math.atan2(px, pz)
            s += angle * ARC
            y += py
            bulge += sqrt(px * px + pz * pz) - radius(at(py), angle)
        }
        check(s.size == CONTROLS)
        val lowest = y.min()
        for (k in -6..6) for (h in listOf(lowest - 0.045, 0.135)) {
            s += k * 0.03
            y += h
            bulge += 0.0
        }
        for (side in listOf(-1, 1)) for (k in 0..4) {
            s += side * 0.20
            y += -0.06 + 0.04 * k
            bulge += 0.0
        }
        val n = s.size
        val inverse = invert(Array(n) { i ->
            DoubleArray(n) { j -> kernel(s[i] - s[j], y[i] - y[j]) + if (i == j) SMOOTHING else 0.0 }
        })

        val rows = rows()
        val movingList = ArrayList<Int>()
        val influenceList = ArrayList<FloatArray>()
        val near = DoubleArray(n)
        for (r in 0 until ROWS) for (k in 0 until AROUND) {
            val angle = 2 * PI * k / AROUND - PI
            val p = rows[r]
            var out = radius(p, angle)
            val v = r * AROUND + k
            for (j in 0 until n) near[j] = kernel(angle * ARC - s[j], p[0] - y[j])
            if (near.max() > 1e-4) {
                val w = DoubleArray(n) { i -> (0 until n).sumOf { j -> near[j] * inverse[j][i] } }
                for (i in 0 until n) out += w[i] * bulge[i]
                movingList += v
                influenceList += FloatArray(CONTROLS) { w[it].toFloat() }
            }
            rest[3 * v] = (out * sin(angle)).toFloat()
            rest[3 * v + 1] = p[0].toFloat()
            rest[3 * v + 2] = (out * cos(angle)).toFloat()
        }
        moving = movingList.toIntArray()
        influence = influenceList.toTypedArray()
    }

    /** Write all vertices ([STRIDE] numbers each) for the displacement of the left and right side. */
    fun fill(displacement: List<PointSet>, out: FloatArray) {
        val d = FloatArray(3 * CONTROLS) { displacement[it / 57].values[it % 57].toFloat() }
        for (v in 0 until AROUND * ROWS) {
            val o = v * STRIDE
            for (i in 0..2) out[o + i] = rest[3 * v + i]
            out[o + 6] = 0f
            out[o + 7] = 0f
        }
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
            out[o] += x
            out[o + 1] += y
            out[o + 2] += z
            out[o + 6] = sqrt(x * x + y * y + z * z)
        }
        for (r in 0 until ROWS) for (k in 0 until AROUND) {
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
            val o = (r * AROUND + k) * STRIDE
            out[o + 3] = nx / size
            out[o + 4] = ny / size
            out[o + 5] = nz / size
        }
        // How far the surroundings stand in front of the surface, at about 1 and 3 cm.
        for (r in 0 until ROWS) for (k in 0 until AROUND) {
            val o = (r * AROUND + k) * STRIDE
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
            out[o + 7] = (1.6f * hollow).coerceIn(0f, 1f)
        }
    }

    private fun at(y: Double): DoubleArray {
        var low = 0.0
        var high = PROFILE.size - 1.0
        repeat(40) { val t = (low + high) / 2; if (profile(t)[0] < y) low = t else high = t }
        return profile(low)
    }

    /** Rows at equal distances along the outline, so that the shoulders are as fine as the chest. */
    private fun rows(): List<DoubleArray> {
        val fine = List(2001) { profile(it * (PROFILE.size - 1) / 2000.0) }
        val length = DoubleArray(fine.size)
        for (i in 1 until fine.size) {
            val a = fine[i - 1]
            val b = fine[i]
            length[i] = length[i - 1] + sqrt((b[0] - a[0]).pow(2) + (b[1] - a[1]).pow(2))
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
