package com.example.natupydemo

import kotlin.math.cos
import kotlin.math.sin

/** Turns the arms. All matrices are 4x4, column by column, as OpenGL wants them. */
object Pose {
    private const val SWING_DEG = 31.0 // one arm at arm = 1: NatuPy counts 62 degrees between the two

    /**
     * Writes one matrix per [Bone].
     *
     * @param arm arm swing as in the model, -1 to 1: + is the left arm forward
     * @param bend how far the elbows are bent, in degrees
     */
    fun write(arm: Double, bend: Double, out: FloatArray) {
        for (b in Bone.entries) identity(out, 16 * b.ordinal)
        for ((side, shoulder) in listOf(1.0 to Bone.ARM_L, -1.0 to Bone.ARM_R)) {
            val forward = side * arm
            val swing = SWING_DEG * forward - 0.12 * bend // bent arms are carried a little further back
            val elbow = bend * (1 + 0.18 * forward)
            val upper = about(shoulder, turn(-swing, 0.0))
            val lower = times(upper, about(Bone.entries[shoulder.ordinal + 1], turn(-elbow, -0.05 * side * bend)))
            upper.copyInto(out, 16 * shoulder.ordinal)
            lower.copyInto(out, 16 * (shoulder.ordinal + 1))
            lower.copyInto(out, 16 * (shoulder.ordinal + 2))
        }
    }

    private fun identity(out: FloatArray, at: Int) {
        for (i in 0..15) out[at + i] = if (i % 5 == 0) 1f else 0f
    }

    /** First [x] degrees around the left-right axis, then [y] around the vertical one. */
    private fun turn(x: Double, y: Double): FloatArray {
        val cx = cos(Math.toRadians(x))
        val sx = sin(Math.toRadians(x))
        val cy = cos(Math.toRadians(y))
        val sy = sin(Math.toRadians(y))
        val m = doubleArrayOf(cy, 0.0, -sy, 0.0, sy * sx, cx, cy * sx, 0.0, sy * cx, -sx, cy * cx, 0.0, 0.0, 0.0, 0.0, 1.0)
        return FloatArray(16) { m[it].toFloat() }
    }

    /** The same rotation, but around the joint of [bone]. */
    private fun about(bone: Bone, m: FloatArray): FloatArray {
        val j = FloatArray(3) { Body.joints[3 * bone.ordinal + it] }
        for (i in 0..2) m[12 + i] = j[i] - m[i] * j[0] - m[4 + i] * j[1] - m[8 + i] * j[2]
        return m
    }

    private fun times(a: FloatArray, b: FloatArray) = FloatArray(16) { i ->
        var s = 0f
        for (k in 0..3) s += a[4 * k + i % 4] * b[4 * (i / 4) + k]
        s
    }
}
