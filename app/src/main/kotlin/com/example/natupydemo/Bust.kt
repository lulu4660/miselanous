package com.example.natupydemo

import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.sqrt
import natupy.BodyPoint
import natupy.PointSet

/**
 * The body with a chest of the chosen size, which follows the displacement of the 19 points of each side.
 *
 * The shape comes from MakeHuman. Its size follows [volumeMl]; the movement between the points is a smooth
 * average of the points around, not a result of the model.
 */
class Bust(volumeMl: Double, rests: List<PointSet>) {
    companion object {
        /** Position, normal, displacement in metres, and how little light there is. */
        const val STRIDE = 8
        // Volume of one side for the medium shape, and how much the large one has more and the small one less.
        private const val MEDIUM_ML = 260.0
        private const val LARGE_ML = 857.0
        private const val SMALL_ML = 137.0
        private const val POINTS = 19
        private const val REACH = 0.026 // m, how far each point is felt
    }

    /** All vertices, standing still. */
    val still = FloatArray(STRIDE * Body.count)
    private val moving: IntArray
    private val influence: Array<FloatArray>
    private val shaded: IntArray
    private val faces: IntArray
    private val sum = FloatArray(3 * Body.count)
    /** The body as it is now: the normals also need the vertices next to those that change. */
    private val now: FloatArray

    init {
        val larger = volumeMl > MEDIUM_ML
        val size = ((volumeMl - MEDIUM_ML) / if (larger) LARGE_ML else SMALL_ML).toFloat()
        val change = if (larger) Body.large else Body.small
        for (v in 0 until Body.count) {
            for (i in 0..2) {
                still[STRIDE * v + i] = Body.position[3 * v + i] +
                    if (v < Body.chest) abs(size) * change[3 * v + i] else 0f
            }
            val medium = Body.shade[0][v]
            still[STRIDE * v + 7] = medium + abs(size) * (Body.shade[if (larger) 2 else 1][v] - medium)
        }
        normals(IntArray(Body.count) { it }, Body.triangles, still)
        now = still.copyOf()

        // Where the chest is soft: where it differs most between small and large.
        val soft = FloatArray(Body.chest) { v ->
            var d = 0f
            for (i in 0..2) d += (Body.large[3 * v + i] - Body.small[3 * v + i]).let { it * it }
            sqrt(d)
        }
        val most = soft.max()

        val movingList = ArrayList<Int>()
        val influenceList = ArrayList<FloatArray>()
        // The tip and the lower end of each side, to lay the points of NatuPy over this shape.
        val sides = listOf(1f, -1f).map { side ->
            val own = (0 until Body.chest).filter { still[STRIDE * it] * side > 0.02f && Body.cloth[it] > 0 }
            val tip = own.maxBy { still[STRIDE * it + 2] }
            val fold = own.filter { soft[it] > 0.15f * most }.minOf { still[STRIDE * it + 1] }
            floatArrayOf(still[STRIDE * tip], still[STRIDE * tip + 1], fold)
        }
        val lowest = BodyPoint.entries.minOf { rests[0][it].y } - 0.02
        for (v in 0 until Body.chest) {
            val amount = ((soft[v] / most - 0.03f) / 0.42f).coerceIn(0f, 1f).let { it * it * (3 - 2 * it) }
            if (amount <= 0f) continue
            val w = DoubleArray(2 * POINTS)
            for (s in 0..1) {
                val (tipX, tipY, fold) = sides[s]
                val tip = rests[s][BodyPoint.N3]
                val dx = (still[STRIDE * v] - tipX).toDouble()
                var dy = (still[STRIDE * v + 1] - tipY).toDouble()
                if (dy < 0) dy *= (tip.y - lowest) / (tipY - fold)
                for (p in BodyPoint.entries) {
                    val q = rests[s][p]
                    val d = (q.x - tip.x - dx).let { it * it } + (q.y - tip.y - dy).let { it * it }
                    w[s * POINTS + p.ordinal] = exp(-d / (2 * REACH * REACH)) + 1e-12
                }
            }
            val all = w.sum()
            movingList += v
            influenceList += FloatArray(w.size) { (w[it] / all * amount).toFloat() }
        }
        moving = movingList.toIntArray()
        influence = influenceList.toTypedArray()

        shaded = IntArray(Body.changing) { it }
        val near = ArrayList<Int>()
        val t = Body.triangles
        for (k in t.indices step 3) {
            if (t[k] < Body.changing || t[k + 1] < Body.changing || t[k + 2] < Body.changing) {
                for (i in 0..2) near += t[k + i]
            }
        }
        faces = near.toIntArray()
    }

    /** Write the first [Body.changing] vertices for the displacement of the left and right side. */
    fun fill(displacement: List<PointSet>, to: FloatArray) {
        val d = FloatArray(6 * POINTS) { displacement[it / (3 * POINTS)].values[it % (3 * POINTS)].toFloat() }
        for (m in moving.indices) {
            val w = influence[m]
            var x = 0f
            var y = 0f
            var z = 0f
            for (i in w.indices) {
                x += w[i] * d[3 * i]
                y += w[i] * d[3 * i + 1]
                z += w[i] * d[3 * i + 2]
            }
            val o = moving[m] * STRIDE
            now[o] = still[o] + x
            now[o + 1] = still[o + 1] + y
            now[o + 2] = still[o + 2] + z
            now[o + 6] = sqrt(x * x + y * y + z * z)
        }
        normals(shaded, faces, now)
        now.copyInto(to, endIndex = Body.changing * STRIDE)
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
            val nx = uy * vz - uz * vy
            val ny = uz * vx - ux * vz
            val nz = ux * vy - uy * vx
            for (i in 0..2) {
                val o = 3 * triangles[t + i]
                sum[o] += nx
                sum[o + 1] += ny
                sum[o + 2] += nz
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
}
