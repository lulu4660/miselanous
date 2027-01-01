package natupy

/**
 * A [SwayModel] for any volume from the smallest to the largest one of NatuPy.
 *
 * Between two sizes that have coefficients, both models run and their results are mixed in proportion.
 * This is an addition of the Android port: the mixture itself was not compared with finite element analysis.
 */
class SwayBlend(
    val volumeMl: Double,
    val condition: Condition,
    adult: Boolean,
    side: Side = Side.LEFT,
    softness: Double = 1.0,
    damping: Double = 1.0,
) {
    companion object {
        val RANGE = SwayModel.VOLUMES_ML.first()..SwayModel.VOLUMES_ML.last()
    }

    private val lower: SwayModel
    private val upper: SwayModel?
    private val share: Double

    /** Standing positions of the points. */
    val rest: PointSet

    init {
        if (!adult) throw NotAdultException()
        require(volumeMl in RANGE) { "volumeMl must be within ${RANGE.start} to ${RANGE.endInclusive} (one breast): $volumeMl" }
        val below = SwayModel.VOLUMES_ML.last { it <= volumeMl }
        val above = SwayModel.VOLUMES_ML.first { it >= volumeMl }
        lower = SwayModel(below, condition, adult, side, softness, damping)
        upper = if (above > below) SwayModel(above, condition, adult, side, softness, damping) else null
        share = if (above > below) (volumeMl - below) / (above - below) else 0.0
        rest = mix(lower.rest, upper?.rest)
    }

    private fun mix(a: PointSet, b: PointSet?) =
        if (b == null) a else PointSet(DoubleArray(a.values.size) { a.values[it] + share * (b.values[it] - a.values[it]) })

    /** See [SwayModel.step]. */
    fun step(dt: Double, drive: DoubleArray, arm: Double = 0.0) = mix(lower.step(dt, drive, arm), upper?.step(dt, drive, arm))

    /** See [SwayModel.tune]. */
    fun tune(softness: Double, damping: Double) {
        lower.tune(softness, damping)
        upper?.tune(softness, damping)
    }

    /** See [SwayModel.reset]. */
    fun reset() {
        lower.reset()
        upper?.reset()
    }

    /** See [SwayModel.positions]. */
    fun positions(displacement: PointSet) = PointSet(DoubleArray(rest.values.size) { rest.values[it] + displacement.values[it] })
}
