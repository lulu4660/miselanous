/*
 * Kotlin port of NatuPy 0.1.0 (https://github.com/mino-minomushi/NatuPy), file src/natupy/drive.py.
 * Copyright (c) 2026 るー (@ru__ru__ru__ru). MIT License, see LICENSE.
 */
package natupy

import kotlin.math.atan2
import kotlin.math.sqrt

/** Difference between the two upper arms that counts as 1. */
const val ARM_SWING_DEG = 62.0

/** Arm input from the upper-arm angles seen from the thorax (degrees, hanging = 0, forward = +). */
fun armSwing(leftDeg: Double, rightDeg: Double) = ((leftDeg - rightDeg) / ARM_SWING_DEG).coerceIn(-1.0, 1.0)

/**
 * Turn an animated thorax into the input of [SwayModel]: one nine-number drive per frame.
 *
 * Accelerations are second derivatives, so smooth captured data before calling this.
 *
 * @param positions world position of the thorax origin (m, y up), on the midline of the trunk, placed so
 *   that the standing point N3 falls at `SwayModel.rest[BodyPoint.N3]`
 * @param rotations 3x3 matrices (`m[row][column]`) whose columns are the body's left, up and forward axes in the world
 * @param loop the frame after the last one is the first one again (in-place cycle)
 */
fun driveFromPoses(
    positions: List<Vec3>,
    rotations: List<Array<DoubleArray>>,
    fps: Double,
    loop: Boolean = false,
): List<DoubleArray> {
    val n = positions.size
    require(n == rotations.size && n >= 3 && fps > 0) {
        "need at least 3 frames, as many rotations as positions, and fps > 0"
    }
    if (loop) {
        val pad = 12
        val index = (-pad until n + pad).map { it.mod(n) }
        return driveFromPoses(index.map { positions[it] }, index.map { rotations[it] }, fps).subList(pad, pad + n)
    }
    val h = 1.0 / fps
    val acc = listOf<(Vec3) -> Double>({ it.x }, { it.y }, { it.z }).map { axis ->
        splineSecondDerivative(DoubleArray(n) { axis(positions[it]) }, h)
    }
    val turn = List(n - 1) { k -> rotationVector(relative(rotations[k], rotations[k + 1])).also { r -> for (i in 0..2) r[i] /= h } }
    val omega = List(n) { k ->
        when (k) {
            0 -> turn.first()
            n - 1 -> turn.last()
            else -> DoubleArray(3) { (turn[k - 1][it] + turn[k][it]) / 2 }
        }
    }
    val alpha = List(n) { k ->
        val j = k.coerceIn(1, n - 2)
        DoubleArray(3) { (turn[j][it] - turn[j - 1][it]) / h }
    }
    return List(n) { k ->
        val world = doubleArrayOf(-acc[0][k], -acc[1][k] - GRAVITY, -acc[2][k])
        val r = rotations[k]
        DoubleArray(3) { i -> r[0][i] * world[0] + r[1][i] * world[1] + r[2][i] * world[2] } + omega[k] + alpha[k]
    }
}

/** aᵀ b: the rotation from frame a to frame b, seen from the body. */
private fun relative(a: Array<DoubleArray>, b: Array<DoubleArray>) =
    Array(3) { i -> DoubleArray(3) { j -> a[0][i] * b[0][j] + a[1][i] * b[1][j] + a[2][i] * b[2][j] } }

private fun rotationVector(r: Array<DoubleArray>): DoubleArray {
    val axis = doubleArrayOf(r[2][1] - r[1][2], r[0][2] - r[2][0], r[1][0] - r[0][1])
    val sine = sqrt(axis[0] * axis[0] + axis[1] * axis[1] + axis[2] * axis[2]) / 2
    val angle = atan2(sine, (r[0][0] + r[1][1] + r[2][2] - 1) / 2)
    val k = if (angle < 1e-6) 0.5 else angle / (2 * sine)
    return DoubleArray(3) { k * axis[it] }
}

/** Second derivatives of the cubic spline through y; the end frames repeat their neighbours. */
private fun splineSecondDerivative(y: DoubleArray, h: Double): DoubleArray {
    val n = y.size
    val c = DoubleArray(n)
    val d = DoubleArray(n)
    for (i in 1 until n - 1) {
        val m = 4 - c[i - 1]
        c[i] = 1 / m
        d[i] = (6 * (y[i + 1] - 2 * y[i] + y[i - 1]) / (h * h) - d[i - 1]) / m
    }
    val s = DoubleArray(n)
    for (i in n - 2 downTo 1) s[i] = d[i] - c[i] * s[i + 1]
    s[0] = s[1]
    s[n - 1] = s[n - 2]
    return s
}
