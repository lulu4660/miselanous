package com.example.natupydemo

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** The body made by tools/body.py: a close-fitting top and trousers, and the skin that clothes can leave free. */
object Body {
    const val SKIN: Byte = 0
    const val TOP: Byte = 1
    const val TROUSERS: Byte = 2

    val count: Int
    /** Vertices whose place depends on the size of the chest; they come first. */
    val chest: Int
    /** The chest and the vertices beside it, whose normals change with it. */
    val changing: Int
    /** These and the rest of the top on the trunk, which a loose garment moves as well. */
    val loose: Int
    /** Joints at which the bones turn, three numbers each, in the order of [Bone]. */
    val joints: FloatArray
    /** Three numbers per vertex in metres, for a medium chest. */
    val position: FloatArray
    /** What to add for a small and for a large chest. */
    val small: FloatArray
    val large: FloatArray
    /** Place on the body before it was posed, and distance to the armhole: four numbers per vertex. */
    val rest: FloatArray
    /** Length along the arm from the shoulder joint, negative on the trunk. */
    val arm: FloatArray
    /** How little light reaches each vertex, 0 to 1, for a medium, small and large chest. */
    val shade: List<FloatArray>
    /** One of [SKIN], [TOP] and [TROUSERS] per vertex. */
    val surface: ByteArray
    /** Four bones per vertex and how much each one counts, 255 in all. */
    val bones: ByteArray
    val weights: ByteArray
    val triangles: IntArray

    init {
        val stream = checkNotNull(Body::class.java.getResourceAsStream("/body.bin")) { "body.bin is missing" }
        val data = ByteBuffer.wrap(stream.use { it.readBytes() }).order(ByteOrder.LITTLE_ENDIAN)
        count = data.int
        val faces = data.int
        chest = data.int
        changing = data.int
        loose = data.int
        check(data.int == Bone.entries.size)
        fun shorts(n: Int, unit: Float) = FloatArray(n) { data.short * unit }
        fun bytes(n: Int) = ByteArray(n).also { data.get(it) }
        joints = FloatArray(3 * Bone.entries.size) { data.float }
        position = shorts(3 * count, 5e-5f)
        small = shorts(3 * chest, 1e-5f)
        large = shorts(3 * chest, 1e-5f)
        val place = shorts(3 * count, 5e-5f)
        val edge = shorts(count, 2e-5f)
        arm = shorts(count, 2e-5f)
        rest = FloatArray(4 * count) { if (it % 4 < 3) place[3 * (it / 4) + it % 4] else edge[it / 4] }
        shade = List(3) { bytes(count).let { b -> FloatArray(count) { i -> (b[i].toInt() and 0xff) / 255f } } }
        surface = bytes(count)
        bones = bytes(4 * count)
        weights = bytes(4 * count)
        triangles = IntArray(3 * faces) { data.int }
    }
}

/** The bones that can turn. Everything else follows the trunk. */
enum class Bone { TRUNK, ARM_L, FOREARM_L, HAND_L, ARM_R, FOREARM_R, HAND_R, THIGH_L, CALF_L, THIGH_R, CALF_R }
