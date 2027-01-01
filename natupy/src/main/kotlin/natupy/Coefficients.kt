package natupy

import java.util.concurrent.ConcurrentHashMap

/** The coefficients of one volume and condition, read once from the bundled data files. */
internal class Coefficients(root: Map<String, Any?>) {
    class Strap(val direction: DoubleArray, val slack: Double, val damping: Double)
    class PointReadout(val rest: DoubleArray, val limit: Double, val weights: Array<DoubleArray>)
    class Extra(c: Map<String, Any?>) {
        private val memory = c.map("memory")
        val tau = memory.vector("tau")
        val level = memory.number("level")
        val armWeight = memory.number("arm_weight")
        val memoryWeights = c.matrix("memory_weights")
        val stateWeights = c.matrix("state_weights")
        val vertical = c.vector("vertical")
        val verticalLevel = c.number("vertical_level")
        val soften = c.number("vertical_soften")
    }

    private val dynamics = root.map("dynamics")
    val center = dynamics.vector("center")
    val force = dynamics.matrix("force")
    val spin = dynamics.matrix("spin")
    val spinSquared = dynamics.matrix("spin_squared")
    val arm = dynamics.vector("arm")
    val stiffness = dynamics.matrix("stiffness")
    val damping = dynamics.matrix("damping")
    val corner = dynamics.number("corner")
    val stopRadius = dynamics.map("stop").number("radius")
    val stopStiffness = dynamics.map("stop").number("stiffness")
    val straps = (dynamics["straps"] as List<*>).map {
        val s = it.asMap()
        Strap(s.vector("direction"), s.number("slack"), s.number("damping"))
    }

    val bendLimit = root.map("readout").number("bend_limit")
    val points = BodyPoint.entries.map {
        val p = root.map("readout").map("points").map(it.name)
        PointReadout(p.vector("rest"), p.number("limit"), p.matrix("weights"))
    }
    val extra = if ("readout400" in root) Extra(root.map("readout400")) else null
    val historyCapMm = root.map("history").number("cap_mm")
    val historyWeights = root.map("history").matrix("weights")

    companion object {
        private val cache = ConcurrentHashMap<String, Coefficients>()

        fun load(volumeMl: Double, condition: Condition): Coefficients {
            val volume = if (volumeMl % 1.0 == 0.0) volumeMl.toInt().toString() else volumeMl.toString()
            val name = "${volume}_${condition.name.lowercase(java.util.Locale.ROOT)}.json"
            return cache.getOrPut(name) {
                val stream = checkNotNull(Coefficients::class.java.getResourceAsStream("/natupy/$name")) {
                    "missing coefficient file $name"
                }
                Coefficients(Json.parse(stream.use { String(it.readBytes(), Charsets.US_ASCII) }).asMap())
            }
        }
    }
}

@Suppress("UNCHECKED_CAST")
internal fun Any?.asMap() = this as Map<String, Any?>
internal fun Map<String, Any?>.map(key: String) = getValue(key).asMap()
internal fun Map<String, Any?>.number(key: String) = getValue(key) as Double
internal fun Map<String, Any?>.vector(key: String) = getValue(key) as DoubleArray
internal fun Map<String, Any?>.matrix(key: String) =
    (getValue(key) as List<*>).map { it as DoubleArray }.toTypedArray()
