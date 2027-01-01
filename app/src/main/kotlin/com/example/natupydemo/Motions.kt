package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.roundToInt
import kotlin.math.sin
import natupy.SwayModel
import natupy.Vec3
import natupy.driveFromPoses

/** Simulation steps per second. NatuPy recommends 60 or more. */
const val SIM_HZ = 120

/** Gives the thorax input of each simulation step, and how the body looks at that moment. */
interface Motion {
    fun drive(step: Int): DoubleArray
    fun arm(step: Int): Double = 0.0

    /** Position (m, around the mean) and rotation (columns: left, up, forward) of the trunk, for display. */
    fun position(step: Int): Vec3 = Vec3(0.0, 0.0, 0.0)
    fun rotation(step: Int): Array<DoubleArray> = UPRIGHT

    /** How far the elbows are bent and the left thigh is swung forward, in degrees, for display. */
    fun bend(step: Int): Double = 0.0
    fun thigh(step: Int): Double = 0.0

    companion object {
        val UPRIGHT = arrayOf(doubleArrayOf(1.0, 0.0, 0.0), doubleArrayOf(0.0, 1.0, 0.0), doubleArrayOf(0.0, 0.0, 1.0))
    }
}

object Still : Motion {
    private val rest = SwayModel.atRest()
    override fun drive(step: Int) = rest
}

/**
 * Moving on the spot, one cycle being two steps.
 *
 * At the start of the cycle the left foot carries the body and the legs pass each other; a quarter later the
 * left arm and the right leg are in front.
 *
 * @param seconds length of a cycle
 * @param bounce how far the trunk is above its mean while the legs pass, in metres: negative when running
 *   (the leg gives way), positive when walking (the leg is a stilt)
 * @param impact how much sharper the landing is than a sine wave
 * @param surge forward and back, [sway] left and right, in metres
 * @param twist left shoulder forward with the left arm, [roll] towards the carrying leg, [lean] forward, in radians
 */
class Cycle(
    seconds: Double,
    private val bounce: Double = 0.0,
    private val impact: Double = 0.0,
    private val surge: Double = 0.0,
    private val sway: Double = 0.0,
    private val twist: Double = 0.0,
    private val roll: Double = 0.0,
    private val lean: Double = 0.0,
    private val armSwing: Double = 0.0,
    private val elbows: Double = 0.0,
    private val stride: Double = 0.0,
) : Motion {
    private val frames = (seconds * SIM_HZ).roundToInt()
    private val rest = SwayModel.atRest()
    private val drives = driveFromPoses(
        List(frames) { place(it, 1.0) }, List(frames) { attitude(it, 1.0) }, fps = SIM_HZ.toDouble(), loop = true,
    )

    private fun angle(step: Int) = 2 * PI * (step % frames) / frames

    private fun place(step: Int, amount: Double): Vec3 {
        val a = angle(step)
        return Vec3(
            amount * sway * cos(a),
            amount * bounce * (cos(2 * a) + impact * cos(4 * a)),
            -amount * surge * sin(2 * a),
        )
    }

    private fun attitude(step: Int, amount: Double): Array<DoubleArray> {
        val a = angle(step)
        return times(
            around(1, -amount * twist * sin(a)),
            times(around(0, amount * (lean + 0.15 * lean * cos(2 * a))), around(2, -amount * roll * cos(a))),
        )
    }

    /** The motion grows from standing within about a second, instead of starting with a jerk. */
    private fun grown(step: Int) = (step / (1.2 * SIM_HZ)).coerceAtMost(1.0).let { it * it * (3 - 2 * it) }

    override fun drive(step: Int): DoubleArray {
        val g = grown(step)
        val d = drives[step % frames]
        return if (g == 1.0) d else DoubleArray(9) { rest[it] + g * (d[it] - rest[it]) }
    }

    override fun arm(step: Int) = grown(step) * armSwing * sin(angle(step))
    override fun position(step: Int) = place(step, grown(step))
    override fun rotation(step: Int) = attitude(step, grown(step))
    override fun bend(step: Int) = grown(step) * elbows
    override fun thigh(step: Int) = -grown(step) * stride * sin(angle(step))

    companion object {
        /** @param speed 1 = usual pace; steps get quicker, not longer */
        fun run(speed: Double = 1.0) = Cycle(
            0.78 / speed, bounce = -0.040, impact = 0.06, surge = 0.007, sway = 0.010, twist = 0.13, roll = 0.025,
            lean = 0.10, armSwing = 0.75, elbows = 84.0, stride = 30.0,
        )

        fun walk(speed: Double = 1.0) = Cycle(
            1.08 / speed, bounce = 0.019, surge = 0.006, sway = 0.018, twist = 0.07, roll = 0.03, lean = 0.02,
            armSwing = 0.45, elbows = 16.0, stride = 20.0,
        )

        fun twist(speed: Double = 1.0) = Cycle(1.1 / speed, sway = 0.008, twist = 0.50, armSwing = 0.15, elbows = 60.0)

        /** Rotation around the axis left (0), up (1) or forward (2). */
        private fun around(axis: Int, angle: Double): Array<DoubleArray> {
            val c = cos(angle)
            val s = sin(angle)
            val i = (axis + 1) % 3
            val j = (axis + 2) % 3
            return Array(3) { DoubleArray(3) }.also {
                it[axis][axis] = 1.0
                it[i][i] = c
                it[j][j] = c
                it[i][j] = -s
                it[j][i] = s
            }
        }

        private fun times(a: Array<DoubleArray>, b: Array<DoubleArray>) =
            Array(3) { i -> DoubleArray(3) { j -> a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j] } }
    }
}

/**
 * How a loose garment swings: a pendulum sideways and front to back, and a twist that lags behind the trunk.
 * Simple physics of this app, not part of NatuPy.
 */
class Sway {
    /** At the lower end of a long garment: left and forward in metres, twist in radians. */
    val offset = DoubleArray(3)
    private val speed = DoubleArray(3)

    fun step(dt: Double, drive: DoubleArray) {
        // In the frame of the trunk the cloth is pushed by gravity minus acceleration, and left behind by turns.
        val push = doubleArrayOf(drive[0], drive[2], -0.8 * drive[7])
        for (i in 0..2) {
            speed[i] += dt * (push[i] - STIFF * offset[i] - DAMP * speed[i])
            offset[i] = (offset[i] + dt * speed[i]).coerceIn(-LIMIT[i], LIMIT[i])
        }
    }

    fun reset() {
        offset.fill(0.0)
        speed.fill(0.0)
    }

    private companion object {
        const val STIFF = 55.0 // 1/s²: swings a little faster than once per second
        const val DAMP = 5.0
        val LIMIT = doubleArrayOf(0.05, 0.05, 0.35)
    }
}

/**
 * The phone as the thorax: held upright, screen towards the user. Its sensor axes then match the
 * model's frame for a body facing the user (x = body's left, y = up, z = forward).
 */
class PhoneMotion : Motion {
    private val target = SwayModel.atRest()
    private val smooth = SwayModel.atRest()
    private var started = false

    /** Accelerometer values in m/s². They are acceleration minus gravity, the opposite of the model's input. */
    fun onAccelerometer(v: FloatArray) {
        for (i in 0..2) target[i] = -v[i].toDouble().coerceIn(-40.0, 40.0)
        if (!started) {
            target.copyInto(smooth, endIndex = 3)
            started = true
        }
    }

    /** Gyroscope values in rad/s. */
    fun onGyroscope(v: FloatArray) {
        for (i in 0..2) target[3 + i] = v[i].toDouble().coerceIn(-12.0, 12.0)
    }

    override fun drive(step: Int): DoubleArray {
        for (i in 0..5) {
            val change = KEEP * (target[i] - smooth[i])
            smooth[i] += change
            if (i >= 3) {
                val alpha = (change * SIM_HZ).coerceIn(-300.0, 300.0)
                smooth[3 + i] += KEEP * (alpha - smooth[3 + i])
                if (abs(smooth[3 + i]) < 1e-9) smooth[3 + i] = 0.0
            }
        }
        return smooth.copyOf()
    }

    private companion object {
        /** Low-pass filter of 25 ms: angular acceleration is a derivative, so raw noise would be amplified. */
        val KEEP = 1 - exp(-1.0 / (SIM_HZ * 0.025))
    }
}
