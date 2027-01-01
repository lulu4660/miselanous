package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt
import natupy.PointSet

/**
 * A dressed adult body whose chest passes through the 19 standing points of each side and follows their
 * displacement. Between the points the surface is a smooth interpolation, not a result of the model.
 *
 * Frame of the model, in metres: x = body's left, y = up, z = forward.
 */
class Bust(rests: List<PointSet>) {
    companion object {
        val VERTICES = Body.count
        /** Position, normal, displacement in metres, hollowness (0 = open, 1 = deep fold). */
        const val STRIDE = 8
        /** Fixed on the cloth: standing position, distance to the edge of the top. */
        const val CLOTH = 4
        private const val ARC = 0.11 // m per radian, to measure distances on the unrolled trunk
        private const val WIDTH = 0.034 // m, reach of each point
        private const val SMOOTHING = 0.03
        private const val CONTROLS = 38
        private const val CELL = 0.005 // m, grid used to find neighbours
        private val REACHES = doubleArrayOf(0.010, 0.028)

        private fun kernel(ds: Double, dy: Double) = exp(-(ds * ds + dy * dy) / (2 * WIDTH * WIDTH))
    }

    val cloth = FloatArray(CLOTH * VERTICES)
    private val still = FloatArray(STRIDE * VERTICES)
    private val sum = FloatArray(3 * VERTICES)
    private val moving: IntArray
    private val influence: Array<FloatArray>
    /** Vertices whose normal changes, the triangles around them, and their neighbours for the folds. */
    private val shaded: IntArray
    private val faces: IntArray
    private val around: Array<IntArray>

    /** Arc length on the unrolled trunk, height, and distance in front of the flat trunk of one control point. */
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
        val p = Body.position
        val n = VERTICES
        val s = DoubleArray(n) { atan2(p[3 * it], p[3 * it + 2]) * ARC }
        val radius = DoubleArray(n) { sqrt(p[3 * it].toDouble().pow(2) + p[3 * it + 2].toDouble().pow(2)) }
        val front = (0 until n).filter { Body.trunk[it] > 0 && abs(s[it]) < 0.24 && p[3 * it + 1] in -0.20f..0.27f }.toIntArray()

        val controls = ArrayList<Control>()
        for (set in rests) for (i in 0 until 19) {
            val (px, py, pz) = List(3) { set.values[3 * i + it] }
            val at = atan2(px, pz) * ARC
            // Distance from the axis to the flat trunk there, from the closest vertices.
            var sum = 0.0
            var weight = 0.0
            for (v in front) if (Body.trunk[v] > 0.5f) {
                val d = (s[v] - at).pow(2) + (p[3 * v + 1] - py).pow(2)
                if (d < 0.0004) { val w = exp(-d / 0.00003); sum += w * radius[v]; weight += w }
            }
            controls += Control(at, py, sqrt(px * px + pz * pz) - sum / weight)
        }
        check(controls.size == CONTROLS)
        // The dome sits on the tip; its height is the one that fits the points best.
        val fold = controls.minOf { it.y } - 0.020
        val domes = listOf(0, 19).map { side ->
            val tip = controls[side + 14]
            Dome(tip.s, tip.y + 0.006, tip.y + 0.006 - fold)
        }
        fun dome(s: Double, y: Double) = domes.maxOf { it.at(s, y) }
        val fit = controls.sumOf { it.bulge * dome(it.s, it.y) } / controls.sumOf { dome(it.s, it.y).pow(2) }

        // Anchors keep the surroundings still: along the fold, above the chest and on the sides.
        for (k in -7..7) for (h in listOf(fold - 0.012, 0.145)) controls += Control(k * 0.027, h, 0.0)
        for (side in listOf(-1, 1)) for (k in 0..4) controls += Control(side * 0.205, -0.06 + 0.04 * k, 0.0)
        val m = controls.size
        val inverse = invert(Array(m) { i ->
            DoubleArray(m) { j ->
                kernel(controls[i].s - controls[j].s, controls[i].y - controls[j].y) + if (i == j) SMOOTHING else 0.0
            }
        })
        // What the dome leaves over at the points is spread smoothly around them.
        val left = DoubleArray(m) { if (it < CONTROLS) controls[it].let { c -> c.bulge - fit * dome(c.s, c.y) } else 0.0 }

        for (v in 0 until n) {
            for (i in 0..2) { still[STRIDE * v + i] = p[3 * v + i]; cloth[CLOTH * v + i] = p[3 * v + i] }
            if (Body.trunk[v] == 0f) cloth[CLOTH * v + 1] = 1f // no leggings on the arms
            cloth[CLOTH * v + 3] = Body.edge[v]
        }
        val movingList = ArrayList<Int>()
        val influenceList = ArrayList<FloatArray>()
        val near = DoubleArray(m)
        for (v in front) {
            val y = p[3 * v + 1].toDouble()
            var out = fit * dome(s[v], y)
            for (j in 0 until m) near[j] = kernel(s[v] - controls[j].s, y - controls[j].y)
            if (near.max() > 1e-3) {
                val w = DoubleArray(m) { i -> var t = 0.0; for (j in 0 until m) t += near[j] * inverse[j][i]; t }
                for (i in 0 until m) out += w[i] * left[i]
                // Nothing moves below the fold, nor on the arms.
                val free = ((y - fold + 0.012) / 0.022).coerceIn(0.0, 1.0)
                val scale = free * free * (3 - 2 * free) * Body.trunk[v]
                if (scale > 0) {
                    movingList += v
                    influenceList += FloatArray(CONTROLS) { (w[it] * scale).toFloat() }
                }
            }
            val t = ((0.20 - y) / 0.06).coerceIn(0.0, 1.0)
            out *= t * t * (3 - 2 * t) // back to the sculpted body at the shoulders
            val angle = s[v] / ARC
            still[STRIDE * v] += (out * Body.trunk[v] * sin(angle)).toFloat()
            still[STRIDE * v + 2] += (out * Body.trunk[v] * cos(angle)).toFloat()
        }
        moving = movingList.toIntArray()
        influence = influenceList.toTypedArray()

        // Neighbours on the unrolled trunk, for the shadows in the folds.
        val cells = HashMap<Long, Int>()
        fun key(s: Double, y: Double) = Math.round(s / CELL) * 100000 + Math.round(y / CELL)
        for (v in front) if (Body.trunk[v] > 0.5f) cells[key(s[v], p[3 * v + 1].toDouble())] = v
        fun neighbours(v: Int) = IntArray(4 * REACHES.size) { i ->
            val reach = REACHES[i / 4]
            val a = PI / 4 + PI / 2 * (i % 4)
            cells[key(s[v] + reach * cos(a), p[3 * v + 1] + reach * sin(a))] ?: v
        }

        val all = IntArray(Body.triangles.size) { Body.triangles[it].toInt() and 0xffff }
        normals(IntArray(n) { it }, all, still)
        val frontAround = Array(front.size) { neighbours(front[it]) }
        folds(front, frontAround, all, still)
        for (v in 0 until n) still[STRIDE * v + 7] = (still[STRIDE * v + 7] + Body.shade[v]).coerceAtMost(1f)

        // Only what touches a moving vertex needs a new normal.
        val moves = BooleanArray(n)
        for (v in moving) moves[v] = true
        val touched = BooleanArray(n)
        for (t in all.indices step 3) if (moves[all[t]] || moves[all[t + 1]] || moves[all[t + 2]]) {
            for (i in 0..2) touched[all[t + i]] = true
        }
        shaded = (0 until n).filter { touched[it] }.toIntArray()
        val faceList = ArrayList<Int>()
        for (t in all.indices step 3) if (touched[all[t]] || touched[all[t + 1]] || touched[all[t + 2]]) {
            for (i in 0..2) faceList += all[t + i]
        }
        faces = faceList.toIntArray()
        around = Array(shaded.size) { neighbours(shaded[it]) }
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
        normals(shaded, faces, out)
        folds(shaded, around, faces, out)
        for (v in shaded) out[STRIDE * v + 7] = (out[STRIDE * v + 7] + Body.shade[v]).coerceAtMost(1f)
    }

    /** Average of the directions of the surrounding triangles. */
    private fun normals(which: IntArray, triangles: IntArray, out: FloatArray) {
        for (v in which) for (i in 0..2) sum[3 * v + i] = 0f
        for (t in triangles.indices step 3) {
            val a = triangles[t] * STRIDE
            val b = triangles[t + 1] * STRIDE
            val c = triangles[t + 2] * STRIDE
            val ux = out[b] - out[a]
            val uy = out[b + 1] - out[a + 1]
            val uz = out[b + 2] - out[a + 2]
            val vx = out[c] - out[a]
            val vy = out[c + 1] - out[a + 1]
            val vz = out[c + 2] - out[a + 2]
            var nx = uy * vz - uz * vy
            var ny = uz * vx - ux * vz
            var nz = ux * vy - uy * vx
            // Every triangle counts the same: weighting by size would show the grid.
            val size = sqrt(nx * nx + ny * ny + nz * nz).coerceAtLeast(1e-20f)
            nx /= size
            ny /= size
            nz /= size
            for (i in 0..2) {
                val o = 3 * triangles[t + i]
                sum[o] += nx
                sum[o + 1] += ny
                sum[o + 2] += nz
            }
        }
        // Average with the neighbours, which hides the grid of the mesh.
        repeat(3) {
            for (v in which) for (i in 0..2) out[v * STRIDE + 3 + i] = sum[3 * v + i]
            for (v in which) for (i in 0..2) sum[3 * v + i] = 0f
            for (t in triangles.indices step 3) {
                for (i in 3..5) {
                    val all = out[triangles[t] * STRIDE + i] + out[triangles[t + 1] * STRIDE + i] + out[triangles[t + 2] * STRIDE + i]
                    for (k in 0..2) sum[3 * triangles[t + k] + i - 3] += all
                }
            }
        }
        for (v in which) {
            val nx = sum[3 * v]
            val ny = sum[3 * v + 1]
            val nz = sum[3 * v + 2]
            val size = sqrt(nx * nx + ny * ny + nz * nz).coerceAtLeast(1e-20f)
            val o = v * STRIDE
            out[o + 3] = nx / size
            out[o + 4] = ny / size
            out[o + 5] = nz / size
        }
    }

    /** How far the surroundings stand in front of the surface. */
    private fun folds(which: IntArray, near: Array<IntArray>, triangles: IntArray, out: FloatArray) {
        for (k in which.indices) {
            val o = which[k] * STRIDE
            var hollow = 0f
            for (i in near[k].indices) {
                val q = near[k][i] * STRIDE
                val rise = (out[q] - out[o]) * out[o + 3] + (out[q + 1] - out[o + 1]) * out[o + 4] +
                    (out[q + 2] - out[o + 2]) * out[o + 5]
                hollow += rise / (4 * REACHES[i / 4]).toFloat()
            }
            out[o + 7] = (1.5f * hollow - 0.04f).coerceIn(0f, 1f) * Body.trunk[which[k]]
        }
        // Blur, because the neighbours are only found to within a few millimetres.
        repeat(3) {
            for (v in which) { sum[2 * v] = 0f; sum[2 * v + 1] = 0f }
            for (t in triangles.indices step 3) {
                val a = triangles[t]
                val b = triangles[t + 1]
                val c = triangles[t + 2]
                val all = out[a * STRIDE + 7] + out[b * STRIDE + 7] + out[c * STRIDE + 7]
                sum[2 * a] += all
                sum[2 * b] += all
                sum[2 * c] += all
                sum[2 * a + 1] += 3f
                sum[2 * b + 1] += 3f
                sum[2 * c + 1] += 3f
            }
            for (v in which) out[v * STRIDE + 7] = sum[2 * v] / sum[2 * v + 1]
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
