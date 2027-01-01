package com.example.natupydemo

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Bundle
import android.view.Choreographer
import android.view.View
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.Spinner
import android.widget.TextView
import kotlin.math.roundToInt
import natupy.BodyPoint
import natupy.Condition
import natupy.Side
import natupy.SwayBlend

class MainActivity : Activity(), SensorEventListener, Choreographer.FrameCallback {
    private lateinit var points: PointsView
    private lateinit var bust: BustView
    private lateinit var status: TextView
    private lateinit var hint: TextView
    private lateinit var sensors: SensorManager

    private var volume = 400.0
    private var condition = Condition.NONE
    private var outfit = Outfit()
    private lateinit var conditions: Spinner
    private var softness = 1.0
    private var damping = 1.0
    private var speed = 1.0
    private var chosenMotion = 0
    private var motion: Motion = Cycle.run()
    private val sway = Sway()
    private var models: List<SwayBlend> = emptyList()

    private var shown = BUST
    private var step = 0
    private var drawn = 0
    private var lastFrame = 0L
    private var pending = 0.0
    private var resumed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        sensors = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        points = PointsView(this)
        bust = BustView(this)
        // Lets the emulator test open each display directly.
        shown = intent.getIntExtra("display", BUST).coerceIn(BUST, CARTOON)
        status = TextView(this)
        hint = TextView(this)
        val pad = (16 * resources.displayMetrics.density).toInt()
        // Lets the emulator test open an outfit directly.
        outfit = Outfit(Top.entries[intent.getIntExtra("top", 0).coerceIn(Top.entries.indices)])
        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(pad, 0, pad, pad)
            addView(status)
            addView(hint)
            addClothes(this)
            addChoice(this, R.string.display, resources.getStringArray(R.array.displays).toList(), shown) {
                shown = it
                showPicture()
            }
            val sizes = SwayBlend.RANGE
            addSlider(this, R.string.volume, from = sizes.start, to = sizes.endInclusive, now = volume, live = false) {
                volume = it
                restart()
            }
            conditions = addChoice(this, R.string.condition, resources.getStringArray(R.array.conditions).toList(), condition.ordinal) {
                condition = Condition.entries[it]
                restart()
            }
            addChoice(this, R.string.motion, resources.getStringArray(R.array.motions).toList(), 0) { selectMotion(it) }
            addSlider(this, R.string.speed, from = 0.7, to = 1.3, now = speed, live = false) {
                speed = it
                selectMotion(chosenMotion)
            }
            addSlider(this, R.string.softness, from = 1.0, to = 2.0) {
                softness = it
                tune()
            }
            addSlider(this, R.string.damping, from = 1.0, to = 0.25) {
                damping = it
                tune()
            }
        }
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            fitsSystemWindows = true // keeps the content clear of the system bars
            val pictures = FrameLayout(this@MainActivity).apply {
                addView(bust)
                addView(points)
            }
            addView(pictures, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
            // The controls scroll, so that the picture keeps its room.
            addView(ScrollView(this@MainActivity).apply { addView(controls) }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 0.8f))
        })
        showPicture()
        restart()
    }

    private fun showPicture() {
        bust.visibility = if (shown == POINTS) View.GONE else View.VISIBLE
        points.visibility = if (shown == POINTS) View.VISIBLE else View.GONE
        bust.heat = shown == HEAT
        bust.cartoon = shown == CARTOON
        showHint()
    }

    /** What to wear: a top and trousers, each with its colour, or something at random. */
    private fun addClothes(parent: LinearLayout) {
        lateinit var topColors: Swatches
        lateinit var trousersColors: Swatches
        val tops = addChoice(parent, R.string.top, Top.entries.map { getString(it.label) }, outfit.top.ordinal) {
            val top = Top.entries[it]
            // A random outfit has already set its own colours.
            if (top != outfit.top) wear(outfit.copy(top = top, topColor = top.color))
            topColors.select(outfit.topColor)
            conditions.setSelection(top.support.ordinal)
        }
        topColors = Swatches(this, outfit.topColor) { wear(outfit.copy(topColor = it)) }
        parent.addView(topColors)
        val trousers = addChoice(parent, R.string.trousers, Trousers.entries.map { getString(it.label) }, outfit.trousers.ordinal) {
            val lower = Trousers.entries[it]
            if (lower != outfit.trousers) wear(outfit.copy(trousers = lower, trousersColor = lower.color))
            trousersColors.select(outfit.trousersColor)
        }
        trousersColors = Swatches(this, outfit.trousersColor) { wear(outfit.copy(trousersColor = it)) }
        parent.addView(trousersColors)
        parent.addView(Button(this).apply {
            setText(R.string.random)
            setOnClickListener {
                wear(Outfit(Top.entries.random(), Shade.entries.random(), Trousers.entries.random(), Shade.entries.random()))
                tops.setSelection(outfit.top.ordinal)
                trousers.setSelection(outfit.trousers.ordinal)
                topColors.select(outfit.topColor)
                trousersColors.select(outfit.trousersColor)
            }
        })
    }

    private fun wear(new: Outfit) {
        outfit = new
        shapeBody()
    }

    private fun addChoice(parent: LinearLayout, label: Int, items: List<String>, selected: Int, onChange: (Int) -> Unit): Spinner {
        parent.addView(TextView(this).apply { setText(label) })
        val spinner = Spinner(this)
        spinner.adapter = ArrayAdapter(this, android.R.layout.simple_spinner_dropdown_item, items)
        spinner.setSelection(selected)
        spinner.contentDescription = getString(label)
        var current = selected
        spinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                if (position != current) {
                    current = position
                    onChange(position)
                }
            }

            override fun onNothingSelected(parent: AdapterView<*>?) = Unit
        }
        parent.addView(spinner)
        return spinner
    }

    /** @param live false = tell the new value only when the finger leaves the slider, for what takes a moment */
    private fun addSlider(
        parent: LinearLayout, label: Int, from: Double, to: Double, now: Double = from, live: Boolean = true,
        onChange: (Double) -> Unit,
    ) {
        val text = TextView(this).apply { this.text = getString(label, now) }
        parent.addView(text)
        parent.addView(SeekBar(this).apply {
            max = STEPS
            progress = ((now - from) / (to - from) * STEPS).roundToInt()
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                private var touched = false

                override fun onProgressChanged(bar: SeekBar?, progress: Int, fromUser: Boolean) {
                    val value = from + (to - from) * progress / STEPS
                    text.text = getString(label, value)
                    if (live || !touched) onChange(value)
                }

                override fun onStartTrackingTouch(bar: SeekBar?) {
                    touched = true
                }

                override fun onStopTrackingTouch(bar: SeekBar?) {
                    touched = false
                    if (!live && bar != null) onChange(from + (to - from) * bar.progress / STEPS)
                }
            })
        })
    }

    private fun selectMotion(index: Int) {
        chosenMotion = index
        motion = when (index) {
            0 -> Cycle.run(speed)
            1 -> Cycle.walk(speed)
            2 -> Cycle.twist(speed)
            3 -> Still
            else -> PhoneMotion()
        }
        showHint()
        listen()
        restart()
    }

    private fun showHint() {
        hint.text = when {
            motion !is PhoneMotion -> if (shown == HEAT) getString(R.string.heat_hint) else if (shown != POINTS) getString(R.string.turn_hint) else ""
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) == null -> getString(R.string.sensor_missing)
            else -> getString(R.string.sensor_hint)
        }
    }

    /** The model describes adult bodies only, which is what adult = true states. */
    private fun restart() {
        models = listOf(Side.LEFT, Side.RIGHT).map { SwayBlend(volume, condition, adult = true, it, softness, damping) }
        shapeBody()
        sway.reset()
        step = 0
        pending = 0.0
        lastFrame = 0L
    }

    /** Shaping and dressing the body takes a moment: the previous one stays on screen meanwhile. */
    private fun shapeBody() {
        val current = models
        val worn = outfit
        if (current.isEmpty()) return
        Thread {
            val shape = Bust(current[0].volumeMl, current.map { it.rest }, worn)
            runOnUiThread { if (models === current && outfit === worn) bust.setShape(shape, worn) }
        }.start()
    }

    private fun tune() = models.forEach { it.tune(softness, damping) }

    override fun doFrame(now: Long) {
        if (!resumed) return
        Choreographer.getInstance().postFrameCallback(this)
        // Fixed simulation steps, whatever the refresh rate. A long pause is skipped, not caught up.
        if (lastFrame != 0L) pending += ((now - lastFrame) / 1e9).coerceAtMost(0.1)
        lastFrame = now
        val dt = 1.0 / SIM_HZ
        var moved = emptyList<natupy.PointSet>()
        while (pending >= dt) {
            val drive = motion.drive(step)
            val arm = motion.arm(step)
            moved = models.map { it.step(dt, drive, arm) }
            sway.step(dt, drive)
            pending -= dt
            step++
        }
        if (moved.isEmpty()) return
        if (shown == POINTS) {
            points.show(models.map { it.rest }, models.zip(moved) { model, d -> model.positions(d) })
        } else {
            // 60 pictures per second are enough for the body, even on a 120 Hz screen.
            if (step - drawn >= SIM_HZ / 60 || step < drawn) {
                bust.show(moved, sway, motion, step - 1)
                drawn = step
            }
        }
        status.text = getString(R.string.status, 1000 * moved[0][BodyPoint.N3].y)
    }

    private fun listen() {
        sensors.unregisterListener(this)
        if (!resumed || motion !is PhoneMotion) return
        for (type in intArrayOf(Sensor.TYPE_ACCELEROMETER, Sensor.TYPE_GYROSCOPE)) {
            sensors.getDefaultSensor(type)?.let { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
        }
    }

    override fun onSensorChanged(event: SensorEvent) {
        val phone = motion as? PhoneMotion ?: return
        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> phone.onAccelerometer(event.values)
            Sensor.TYPE_GYROSCOPE -> phone.onGyroscope(event.values)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onResume() {
        super.onResume()
        resumed = true
        bust.onResume()
        lastFrame = 0L
        listen()
        Choreographer.getInstance().postFrameCallback(this)
    }

    override fun onPause() {
        resumed = false
        bust.onPause()
        sensors.unregisterListener(this)
        Choreographer.getInstance().removeFrameCallback(this)
        super.onPause()
    }

    private companion object {
        const val STEPS = 200 // of a slider

        /** Positions in the "displays" list. */
        const val BUST = 0
        const val HEAT = 1
        const val POINTS = 2
        const val CARTOON = 3
    }
}
