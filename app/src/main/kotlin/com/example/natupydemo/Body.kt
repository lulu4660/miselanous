package com.example.natupydemo

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** The sculpted body without the chest, made by tools/body.py. */
object Body {
    val count: Int
    /** Three numbers per vertex, in metres. */
    val position: FloatArray
    /** Distance to the edge of the top in metres, positive inside. */
    val edge: FloatArray
    /** 1 on the trunk, 0 on the arms. */
    val trunk: FloatArray
    /** How little light reaches the surface, 0 to 1. */
    val shade: FloatArray
    /** Three unsigned shorts per triangle. */
    val triangles: ShortArray

    init {
        val stream = checkNotNull(Body::class.java.getResourceAsStream("/body.bin")) { "body.bin is missing" }
        val data = ByteBuffer.wrap(stream.use { it.readBytes() }).order(ByteOrder.LITTLE_ENDIAN)
        count = data.int
        val faces = data.int
        position = FloatArray(3 * count) { data.short / 20000f }
        edge = FloatArray(count) { data.short / 20000f }
        trunk = FloatArray(count) { (data.get().toInt() and 0xff) / 255f }
        shade = FloatArray(count) { (data.get().toInt() and 0xff) / 255f }
        triangles = ShortArray(3 * faces) { data.short }
    }
}
