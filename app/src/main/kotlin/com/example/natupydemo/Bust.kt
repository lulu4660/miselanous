package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import natupy.BodyPoint
import natupy.PointSet

/**
 * The dressed body with a chest of the chosen size, which follows the displacement of the 19 points of each side.
 *
 * The shape comes from MakeHuman. Its size follows [volumeMl]; the movement between the points is a smooth
 * average of the points around, not a result of the model. Loose clothes hang from the widest place above them
 * and swing as [Sway] says.
 */
class Bust(volumeMl: Double, rests: List<PointSet>, outfit: Outfit = Outfit()) {
    companion object {
        /** Position, normal, displacement in metres, and how little light there is. */
        const val STRIDE = 8
        // Volume of one side for the medium shape, and how much the large one has more and the small one less.
        private const val MEDIUM_ML = 260.0
        private const val LARGE_ML = 857.0
        private const val SMALL_ML = 137.0
        private const val POINTS = 19
        private const val REACH = 0.026 // m, how far each point is felt

        // The grid around the trunk on which loose clothes are laid out.
        private const val ANGLES = 96
        private const val LEVELS = 96
        private const val LEVEL = 0.008f // m
        private const val UPPER = 0.25f // height of the first level
        private const val AXIS = -0.03f // the middle of the trunk, front to back
    }

    /** All vertices, standing still. */
    val still = FloatArray(STRIDE * Body.count)
    /** How many of the first vertices [fill] writes. */
    val changing = if (outfit.top.drape > 0f) Body.loose else Body.changing
    private val moving: IntArray
    private val influence: Array<FloatArray>
    /** Vertices of loose cloth, how much each swings, how far it is from the body, and its direction from the axis. */
    private val swinging: IntArray
    private val swing: Array<FloatArray>
    private val shaded: IntArray
    private val faces: IntArray
    private val onlySwinging: IntArray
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
        val everything = IntArray(Body.count) { it }
        normals(everything, Body.triangles, still)
        val hanging = dress(outfit)
        normals(everything, Body.triangles, still)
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
            val own = (0 until Body.chest).filter { still[STRIDE * it] * side > 0.02f && Body.surface[it] == Body.TOP }
            val tip = own.maxBy { still[STRIDE * it + 2] }
            val fold = own.filter { soft[it] > 0.15f * most }.minOf { still[STRIDE * it + 1] }
            floatArrayOf(still[STRIDE * tip], still[STRIDE * tip + 1], fold)
        }
        // Where the points lie on this body, and how much each is blurred by averaging: see below.
        val places = List(2 * POINTS) { i ->
            val (tipX, tipY, fold) = sides[i / POINTS]
            val tip = rests[i / POINTS][BodyPoint.N3]
            val q = rests[i / POINTS][BodyPoint.entries[i % POINTS]]
            val low = BodyPoint.entries.minOf { rests[0][it].y } - 0.02
            val dy = q.y - tip.y
            doubleArrayOf(tipX + q.x - tip.x, tipY + if (dy < 0) dy * (tipY - fold) / (tip.y - low) else dy)
        }
        val blur = Array(2 * POINTS) { i ->
            val w = DoubleArray(2 * POINTS) { j ->
                exp(-((places[i][0] - places[j][0]).let { it * it } + (places[i][1] - places[j][1]).let { it * it }) / (2 * REACH * REACH))
            }
            val all = w.sum()
            DoubleArray(w.size) { w[it] / all }
        }
        val lowest = BodyPoint.entries.minOf { rests[0][it].y } - 0.02
        for (v in 0 until changing) {
            val own = if (v < Body.chest) ((soft[v] / most - 0.03f * (1 - outfit.top.drape)) / (0.42f + 0.45f * outfit.top.drape)).coerceIn(0f, 1f).let { it * it * (3 - 2 * it) } else 0f
            // A hanging cloth goes along with the chest above it, less and less towards the hem.
            val below = (sides[0][2] - still[STRIDE * v + 1]).coerceAtLeast(0f)
            val amount = maxOf(own, 0.75f * (hanging[v] / 0.02f).coerceAtMost(1f) * exp(-below / 0.12f))
            if (amount <= 0.002f) continue
            val w = DoubleArray(2 * POINTS)
            for (s in 0..1) {
                val (tipX, tipY, fold) = sides[s]
                val tip = rests[s][BodyPoint.N3]
                val dx = (still[STRIDE * v] - tipX).toDouble()
                var dy = (still[STRIDE * v + 1] - tipY).toDouble()
                if (dy < 0) dy = maxOf(dy * (tip.y - lowest) / (tipY - fold), lowest - tip.y)
                for (p in BodyPoint.entries) {
                    val q = rests[s][p]
                    val d = (q.x - tip.x - dx).let { it * it } + (q.y - tip.y - dy).let { it * it }
                    w[s * POINTS + p.ordinal] = exp(-d / (2 * REACH * REACH)) + 1e-12
                }
            }
            val all = w.sum()
            movingList += v
            // Averaging flattens the movement. Adding what it takes away at the points gives most of it back.
            influenceList += FloatArray(w.size) { i ->
                var lost = 0.0
                for (k in w.indices) lost += w[k] * blur[k][i]
                ((2 * w[i] - lost) / all * amount).toFloat()
            }
        }
        moving = movingList.toIntArray()
        influence = influenceList.toTypedArray()

        val chestHeight = sides[0][1]
        swinging = (0 until changing).filter { hanging[it] > 0.001f && still[STRIDE * it + 1] < chestHeight }.toIntArray()
        swing = Array(swinging.size) { k ->
            val o = STRIDE * swinging[k]
            val x = still[o]
            val z = still[o + 2] - AXIS
            val r = hypot(x, z)
            val gap = hanging[swinging[k]]
            val depth = ((chestHeight - still[o + 1]) / 0.35f).coerceIn(0f, 1f)
            floatArrayOf((gap / 0.02f).coerceAtMost(1f) * depth * sqrt(depth), gap, x / r, z / r, r)
        }

        shaded = IntArray(changing) { it }
        val moves = moving.toHashSet()
        onlySwinging = swinging.filter { it !in moves }.toIntArray()
        val near = ArrayList<Int>()
        val t = Body.triangles
        for (k in t.indices step 3) {
            if (t[k] < changing || t[k + 1] < changing || t[k + 2] < changing) {
                for (i in 0..2) near += t[k + i]
            }
        }
        faces = near.toIntArray()
    }

    /** Moves the cloth of [still] away from the body. Returns how far it hangs free, in metres per vertex. */
    private fun dress(outfit: Outfit): FloatArray {
        val top = outfit.top
        val hanging = FloatArray(Body.count)
        fun smooth(a: Float, b: Float, x: Float) = ((x - a) / (b - a)).coerceIn(0f, 1f).let { it * it * (3 - 2 * it) }
        fun angle(v: Int) = atan2(still[STRIDE * v], still[STRIDE * v + 2] - AXIS) / (2 * PI.toFloat()) + 0.5f
        fun radius(v: Int) = hypot(still[STRIDE * v], still[STRIDE * v + 2] - AXIS)
        fun level(v: Int) = (UPPER - still[STRIDE * v + 1]) / LEVEL

        // The widest radius above each place, a little less with every step down.
        val own = Array(LEVELS) { FloatArray(ANGLES) }
        for (v in 0 until Body.count) {
            if (Body.surface[v] != Body.TOP || Body.arm[v] > 0f) continue
            val row = level(v).roundToInt()
            if (row in 0 until LEVELS) {
                val k = (angle(v) * ANGLES).toInt().mod(ANGLES)
                own[row][k] = maxOf(own[row][k], radius(v))
            }
        }
        for (row in own) repeat(3) {
            val old = row.copyOf()
            for (k in row.indices) if (old[k] == 0f) row[k] = maxOf(old[(k + 1) % ANGLES], old[(k + ANGLES - 1) % ANGLES])
        }
        val hang = own.map { it.copyOf() }
        for (j in 1 until LEVELS) for (k in 0 until ANGLES) hang[j][k] = maxOf(hang[j][k], hang[j - 1][k] - 0.10f * LEVEL)
        for (row in hang) repeat(14) { // cloth spans the hollow between two high places
            val old = row.copyOf()
            for (k in row.indices) row[k] = maxOf(old[k], 0.5f * (old[(k + 1) % ANGLES] + old[(k + ANGLES - 1) % ANGLES]))
        }
        fun hangAt(a: Float, l: Float): Float {
            val x = a * ANGLES - 0.5f
            val i = floor(x).toInt()
            val y = l.coerceIn(0f, LEVELS - 1.001f)
            val j = y.toInt()
            fun row(r: Int) = hang[r][i.mod(ANGLES)] + (x - i) * (hang[r][(i + 1).mod(ANGLES)] - hang[r][i.mod(ANGLES)])
            return row(j) + (y - j) * (row(j + 1) - row(j))
        }

        val thick = when (top.fabric) { Fabric.KNIT -> 0.0025f; Fabric.FLEECE -> 0.0018f; else -> 0.0006f }
        for (v in 0 until Body.count) {
            val o = STRIDE * v
            val height = Body.rest[4 * v + 1]
            val arm = Body.arm[v]
            when (Body.surface[v]) {
                Body.TROUSERS -> {
                    val ease = 0.0002f + outfit.trousers.ease * smooth(0.15f, 0.08f, height)
                    for (i in 0..2) still[o + i] += ease * still[o + 3 + i]
                }
                Body.TOP -> {
                    val onArm = smooth(-0.02f, 0.06f, arm)
                    // Elastic bands hold the cloth at the sleeve ends and at the hem.
                    val cuff = if (top.bands.second >= 0.04f) smooth(top.sleeve - top.bands.second - 0.03f, top.sleeve - top.bands.second, arm) else 0f
                    val waistband = if (top.ribbedBands && top.hem > 0f) smooth(top.hem + top.bands.third + 0.035f, top.hem + top.bands.third, height) else 0f
                    val collar = smooth(0.545f, 0.450f, height)
                    val free = (1 - 0.8f * maxOf(cuff, waistband)) * maxOf(collar, onArm)
                    val ease = thick * (0.4f + 0.6f * maxOf(collar, onArm)) + top.ease * free
                    for (i in 0..2) still[o + i] += ease * still[o + 3 + i]
                    if (top.drape > 0f && onArm < 1f && arm < 0.02f) {
                        val a = angle(v)
                        val r = radius(v)
                        val loose = (hangAt(a, level(v)) - r).coerceAtLeast(0f) * top.drape * collar * (1 - onArm)
                        val gap = loose * (1 - 0.75f * waistband)
                        // Soft vertical folds where the cloth hangs free.
                        val turn = a * 2 * PI.toFloat()
                        val fold = sin(9 * turn + 2 * sin(3 * turn + 1) + 14 * height) + 0.6f * sin(17 * turn - 9 * height + 2)
                        val out = gap + 0.10f * minOf(loose, 0.030f) * fold
                        still[o] *= (r + out) / r
                        still[o + 2] = AXIS + (still[o + 2] - AXIS) * (r + out) / r
                        hanging[v] = gap
                    }
                }
            }
        }
        return hanging
    }

    /** Write the first [changing] vertices for the displacement of the left and right side and the [Sway] of the cloth. */
    fun fill(displacement: List<PointSet>, sway: DoubleArray, to: FloatArray) {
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
        // What only swings has not been put back by the loop above.
        for (v in onlySwinging) for (i in 0..2) now[STRIDE * v + i] = still[STRIDE * v + i]
        for (k in swinging.indices) {
            val (amount, gap, sx, sz, r) = swing[k]
            var x = amount * (sway[0].toFloat() + sz * r * sway[2].toFloat())
            var z = amount * (sway[1].toFloat() - sx * r * sway[2].toFloat())
            // The body is in the way: cloth can only come in as far as it hangs free.
            val out = x * sx + z * sz
            if (out < -0.8f * gap) {
                x -= (out + 0.8f * gap) * sx
                z -= (out + 0.8f * gap) * sz
            }
            val o = STRIDE * swinging[k]
            now[o] += x
            now[o + 2] += z
        }
        normals(shaded, faces, now)
        now.copyInto(to, endIndex = changing * STRIDE)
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
