package com.example.natupydemo

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.sin
import natupy.SwayModel
import natupy.Vec3
import natupy.driveFromPoses

/** Simulation steps per second. NatuPy recommends 60 or more. */
const val SIM_HZ = 120

/** Gives the thorax input of each simulation step. */
interface Motion {
    fun drive(step: Int): DoubleArray
    fun arm(step: Int): Double = 0.0

    /** Height (m, around the mean) and turn (rad) of the trunk, for display only. */
    fun height(step: Int): Double = 0.0
    fun turn(step: Int): Double = 0.0

    /** How far the elbows are bent, in degrees, for display only. */
    val bend: Double get() = 0.0
}

object Still : Motion {
    private val rest = SwayModel.atRest()
    override fun drive(step: Int) = rest
}

/** In-place cycle: [bounce] metres up and down [bounces] times per cycle, [twist] radians left and right once. */
class Cycle(
    private val frames: Int,
    private val bounces: Int,
    private val bounce: Double,
    private val twist: Double,
    private val armSwing: Double,
    override val bend: Double = 0.0,
) : Motion {
    private val drives = driveFromPoses(
        List(frames) { Vec3(0.0, 1.19 + height(it), 0.0) },
        List(frames) {
            val a = turn(it)
            arrayOf(
                doubleArrayOf(cos(a), 0.0, sin(a)),
                doubleArrayOf(0.0, 1.0, 0.0),
                doubleArrayOf(-sin(a), 0.0, cos(a)),
            )
        },
        fps = SIM_HZ.toDouble(),
        loop = true,
    )

    private fun angle(frame: Int) = 2 * PI * frame / frames

    override fun drive(step: Int) = drives[step % frames]
    override fun arm(step: Int) = armSwing * sin(angle(step % frames))
    override fun height(step: Int) = bounce * cos(bounces * angle(step % frames))
    override fun turn(step: Int) = twist * sin(angle(step % frames))

    companion object {
        fun run() = Cycle(frames = 96, bounces = 2, bounce = 0.04, twist = 0.10, armSwing = 0.6, bend = 82.0)
        fun walk() = Cycle(frames = 132, bounces = 2, bounce = 0.02, twist = 0.07, armSwing = 0.4, bend = 14.0)
        fun twist() = Cycle(frames = 120, bounces = 1, bounce = 0.0, twist = 0.5, armSwing = 0.0)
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
