package com.example.natupydemo

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.view.View
import android.widget.HorizontalScrollView
import android.widget.LinearLayout

/** A row of colours to choose from. The chosen one has a ring. */
@SuppressLint("ViewConstructor")
class Swatches(context: Context, private var chosen: Shade, private val onChoose: (Shade) -> Unit) : HorizontalScrollView(context) {
    private val density = resources.displayMetrics.density
    private val dots: List<View>

    init {
        isHorizontalScrollBarEnabled = false
        val row = LinearLayout(context)
        val size = (48 * density).toInt() // comfortable to touch; the dot itself is smaller
        dots = Shade.entries.map { shade ->
            View(context).apply {
                contentDescription = resources.getString(shade.label)
                isFocusable = true
                setOnClickListener {
                    select(shade)
                    onChoose(shade)
                }
                row.addView(this, LinearLayout.LayoutParams(size, size))
            }
        }
        addView(row)
        select(chosen)
    }

    fun select(shade: Shade) {
        chosen = shade
        for ((dot, each) in dots.zip(Shade.entries)) {
            val on = each == shade
            val circle = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.BLACK or each.rgb)
                setStroke(((if (on) 4 else 1) * density).toInt(), if (on) Color.rgb(37, 99, 235) else Color.rgb(150, 155, 162))
            }
            dot.background = InsetDrawable(circle, ((if (on) 5 else 9) * density).toInt())
            dot.isSelected = on
        }
    }
}
