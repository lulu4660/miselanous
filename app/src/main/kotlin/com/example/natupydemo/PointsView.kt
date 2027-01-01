package com.example.natupydemo

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.view.View
import kotlin.math.min
import natupy.BodyPoint
import natupy.PointSet

/** The 19 points of both sides from the front, and of the left side in profile. Grey = at rest. */
class PointsView(context: Context) : View(context) {
    private val density = resources.displayMetrics.density
    private val restPaint = paint(Color.rgb(190, 196, 205), 1.5f)
    private val linePaint = paint(Color.rgb(37, 99, 235), 2f)
    private val dotPaint = paint(Color.rgb(37, 99, 235), 1f)
    private val tipPaint = paint(Color.rgb(194, 65, 12), 1f)
    private val textPaint = paint(Color.rgb(75, 85, 99), 1f).apply { textSize = 14 * density }
    private val front = resources.getString(R.string.front)
    private val side = resources.getString(R.string.side)

    private var rests: List<PointSet> = emptyList()
    private var moved: List<PointSet> = emptyList()

    /** Left then right, each as absolute positions in the thorax frame. */
    fun show(rests: List<PointSet>, moved: List<PointSet>) {
        this.rests = rests
        this.moved = moved
        invalidate()
    }

    private fun paint(c: Int, width: Float) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = c
        strokeWidth = width * density
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (rests.isEmpty()) return
        // In metres: the front view is 0.44 wide, the profile 0.26, both 0.30 high around y = 0.02.
        val scale = min(width / 0.70f, height / 0.30f)
        val left = (width - 0.70f * scale) / 2
        val middle = height / 2f + 0.02f * scale
        canvas.drawText(front, left + 8 * density, 20 * density, textPaint)
        canvas.drawText(side, left + 0.46f * scale, 20 * density, textPaint)
        for ((sets, isRest) in listOf(rests to true, moved to false)) {
            for (set in sets) {
                drawSet(canvas, set, isRest) { x, y, _ -> Pair(left + (0.22f + x) * scale, middle - y * scale) }
            }
            drawSet(canvas, sets[0], isRest) { _, y, z -> Pair(left + (0.46f + z) * scale, middle - y * scale) }
        }
    }

    private fun drawSet(canvas: Canvas, set: PointSet, rest: Boolean, place: (Float, Float, Float) -> Pair<Float, Float>) {
        val line = if (rest) restPaint else linePaint
        var previous: Pair<Float, Float>? = null
        var row = ' '
        for (p in BodyPoint.entries) {
            val v = set[p]
            val at = place(v.x.toFloat(), v.y.toFloat(), v.z.toFloat())
            val before = previous
            if (before != null && p.name[0] == row) canvas.drawLine(before.first, before.second, at.first, at.second, line)
            val tip = p == BodyPoint.N3
            val dot = if (rest) restPaint else if (tip) tipPaint else dotPaint
            canvas.drawCircle(at.first, at.second, (if (tip) 5f else 3f) * density, dot)
            previous = at
            row = p.name[0]
        }
    }
}
