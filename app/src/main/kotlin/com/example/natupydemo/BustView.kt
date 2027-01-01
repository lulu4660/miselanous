package com.example.natupydemo

import android.annotation.SuppressLint
import android.content.Context
import android.opengl.GLES30
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import android.view.MotionEvent
import java.nio.Buffer
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import javax.microedition.khronos.egl.EGL10
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.egl.EGLDisplay
import javax.microedition.khronos.opengles.GL10
import kotlin.math.sqrt
import natupy.PointSet

/** The mannequin in 3D. Drag to turn it. */
@SuppressLint("ViewConstructor")
class BustView(context: Context) : GLSurfaceView(context) {
    private val scene = BustRenderer(::coarser)
    private var lastX = 0f
    private var lastY = 0f

    init {
        setEGLContextClientVersion(3)
        setEGLConfigChooser(SmoothEdges)
        preserveEGLContextOnPause = true
        setRenderer(scene)
        renderMode = RENDERMODE_WHEN_DIRTY
    }

    /** Colour by displacement instead of showing the top. */
    var heat: Boolean
        get() = scene.heat
        set(value) {
            scene.heat = value
            requestRender()
        }

    /** Flat colours, sharp shadows and ink outlines. */
    var cartoon: Boolean
        get() = scene.cartoon
        set(value) {
            scene.cartoon = value
            requestRender()
        }

    fun setShape(bust: Bust, outfit: Outfit) = scene.setShape(bust, outfit)

    /** Draws the chest with this displacement, the cloth with this [sway] and the body at this [step] of the motion. */
    fun show(displacement: List<PointSet>, sway: Sway, motion: Motion, step: Int) {
        scene.show(displacement, sway, motion, step)
        requestRender()
    }

    /** Fewer pixels, for phones that cannot keep up. */
    private fun coarser(scale: Float) {
        post { holder.setFixedSize((width * scale).toInt(), (height * scale).toInt()) }
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_MOVE) {
            scene.yaw += (event.x - lastX) * 200 / width
            scene.pitch = (scene.pitch + (event.y - lastY) * 200 / width).coerceIn(-35f, 35f)
            requestRender()
        }
        lastX = event.x
        lastY = event.y
        return true
    }
}

/** Four samples per pixel where the phone offers it, for smooth outlines. */
private object SmoothEdges : GLSurfaceView.EGLConfigChooser {
    override fun chooseConfig(egl: EGL10, display: EGLDisplay): EGLConfig {
        for (samples in intArrayOf(4, 0)) {
            val wanted = intArrayOf(
                EGL10.EGL_RED_SIZE, 8, EGL10.EGL_GREEN_SIZE, 8, EGL10.EGL_BLUE_SIZE, 8, EGL10.EGL_DEPTH_SIZE, 16,
                EGL10.EGL_RENDERABLE_TYPE, 0x40, // EGL_OPENGL_ES3_BIT
                EGL10.EGL_SAMPLE_BUFFERS, if (samples > 0) 1 else 0, EGL10.EGL_SAMPLES, samples, EGL10.EGL_NONE,
            )
            val found = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            if (egl.eglChooseConfig(display, wanted, found, 1, count) && count[0] > 0) return checkNotNull(found[0])
        }
        error("no suitable OpenGL configuration")
    }
}

private class BustRenderer(private val coarser: (Float) -> Unit) : GLSurfaceView.Renderer {
    @Volatile var yaw = -30f
    @Volatile var pitch = 5f
    @Volatile var heat = false
    @Volatile var cartoon = false

    // Written by the main thread and read by the GL thread, both under the lock.
    private val lock = Any()
    private var bust: Bust? = null
    private val changing = FloatArray(Body.loose * Bust.STRIDE)
    private var changingSize = 0
    private var outfit = Outfit()
    private var ready = false
    private var newShape = false
    private val trunk = FloatArray(16).also { Matrix.setIdentityM(it, 0) }
    private val bones = FloatArray(16 * Bone.entries.size)

    private val changingBuffer = floats(changing.size)
    private val drawnBones = bones.copyOf()
    private var body = 0
    private var shadow = 0
    private val buffers = IntArray(7)
    private val shadowMap = IntArray(1)
    private val shadowFrame = IntArray(1)
    private val screen = IntArray(1)

    private var width = 1
    private var heightPx = 1
    private val projection = FloatArray(16)
    private val light = FloatArray(16)
    private val view = FloatArray(16)
    private val moved = FloatArray(16)

    private var scale = 1f
    private var pictures = 0
    private var since = 0L

    fun setShape(bust: Bust, outfit: Outfit) = synchronized(lock) {
        this.bust = bust
        this.outfit = outfit
        changingSize = bust.changing * Bust.STRIDE
        bust.still.copyInto(changing, endIndex = changing.size)
        newShape = true
    }

    fun show(displacement: List<PointSet>, sway: Sway, motion: Motion, step: Int) = synchronized(lock) {
        bust?.fill(displacement, sway.offset, changing)
        val r = motion.rotation(step)
        for (row in 0..2) for (column in 0..2) trunk[4 * column + row] = r[row][column].toFloat()
        val p = motion.position(step)
        trunk[12] = p.x.toFloat()
        trunk[13] = p.y.toFloat()
        trunk[14] = p.z.toFloat()
        Pose.write(motion.arm(step), motion.bend(step), motion.thigh(step), bones)
        ready = bust != null
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        body = program("body")
        shadow = program("shadow")
        GLES30.glGenBuffers(buffers.size, buffers, 0)
        upload(REST, floats(Body.rest.size).put(Body.rest), 4 * Body.rest.size)
        upload(SURFACE, bytes(Body.surface), Body.surface.size)
        upload(ARM, floats(Body.arm.size).put(Body.arm), 4 * Body.arm.size)
        upload(BONES, bytes(Body.bones), Body.bones.size)
        upload(WEIGHTS, bytes(Body.weights), Body.weights.size)
        val triangles = ByteBuffer.allocateDirect(4 * Body.triangles.size).order(ByteOrder.nativeOrder())
        triangles.asIntBuffer().put(Body.triangles)
        GLES30.glBindBuffer(GLES30.GL_ELEMENT_ARRAY_BUFFER, buffers[TRIANGLES])
        GLES30.glBufferData(GLES30.GL_ELEMENT_ARRAY_BUFFER, triangles.capacity(), triangles, GLES30.GL_STATIC_DRAW)
        synchronized(lock) { newShape = bust != null } // the buffers of an earlier surface are gone

        GLES30.glGenTextures(1, shadowMap, 0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, shadowMap[0])
        GLES30.glTexStorage2D(GLES30.GL_TEXTURE_2D, 1, GLES30.GL_DEPTH_COMPONENT24, SHADOW_SIZE, SHADOW_SIZE)
        for ((name, value) in listOf(
            GLES30.GL_TEXTURE_COMPARE_MODE to GLES30.GL_COMPARE_REF_TO_TEXTURE,
            GLES30.GL_TEXTURE_MIN_FILTER to GLES30.GL_LINEAR,
            GLES30.GL_TEXTURE_MAG_FILTER to GLES30.GL_LINEAR,
            GLES30.GL_TEXTURE_WRAP_S to GLES30.GL_CLAMP_TO_EDGE,
            GLES30.GL_TEXTURE_WRAP_T to GLES30.GL_CLAMP_TO_EDGE,
        )) GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, name, value)
        GLES30.glGetIntegerv(GLES30.GL_FRAMEBUFFER_BINDING, screen, 0)
        GLES30.glGenFramebuffers(1, shadowFrame, 0)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, shadowFrame[0])
        GLES30.glFramebufferTexture2D(
            GLES30.GL_FRAMEBUFFER, GLES30.GL_DEPTH_ATTACHMENT, GLES30.GL_TEXTURE_2D, shadowMap[0], 0,
        )
        GLES30.glDrawBuffers(1, intArrayOf(GLES30.GL_NONE), 0)
        GLES30.glReadBuffer(GLES30.GL_NONE)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, screen[0])
        GLES30.glEnable(GLES30.GL_DEPTH_TEST)
        GLES30.glClearColor(0.80f, 0.815f, 0.835f, 1f)
        lightMatrix()
    }

    /** The light stays with the camera: a box 1.24 m wide around the body, seen along KEY in body.frag. */
    private fun lightMatrix() {
        val f = floatArrayOf(0.4575f, -0.5083f, -0.7295f)
        val size = sqrt(f[0] * f[0] + f[2] * f[2])
        val s = floatArrayOf(-f[2] / size, 0f, f[0] / size)
        val u = floatArrayOf(s[1] * f[2] - s[2] * f[1], s[2] * f[0] - s[0] * f[2], s[0] * f[1] - s[1] * f[0])
        for ((row, axis) in listOf(s, u, f).withIndex()) {
            for (i in 0..2) light[4 * i + row] = axis[i] / LIGHT_REACH
            light[12 + row] = axis[2] * DISTANCE / LIGHT_REACH
        }
        light[15] = 1f
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        this.width = width
        heightPx = height
        // 0.60 m must fit both ways: from the neck to the hips.
        val aspect = width.toFloat() / height
        val half = maxOf(0.30f, 0.30f / aspect) * 0.5f / DISTANCE
        Matrix.frustumM(projection, 0, -half * aspect, half * aspect, -half, half, 0.5f, 4f)
        pictures = 0
    }

    override fun onDrawFrame(gl: GL10?) {
        watchSpeed()
        var size = 0
        var worn: Outfit
        // Only copying is done under the lock, so that drawing never holds up the simulation.
        synchronized(lock) {
            val shape = bust
            if (!ready || shape == null) {
                GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT or GLES30.GL_DEPTH_BUFFER_BIT)
                return
            }
            if (newShape) {
                upload(SHAPE, floats(shape.still.size).put(shape.still), 4 * shape.still.size)
                newShape = false
            }
            size = changingSize
            worn = outfit
            changingBuffer.position(0)
            changingBuffer.put(changing, 0, size).position(0)
            bones.copyInto(drawnBones)
            Matrix.setIdentityM(view, 0)
            Matrix.translateM(view, 0, 0f, 0f, -DISTANCE)
            Matrix.rotateM(view, 0, pitch, 1f, 0f, 0f)
            Matrix.rotateM(view, 0, yaw, 0f, 1f, 0f)
            Matrix.translateM(view, 0, 0f, 0.065f, 0f)
            Matrix.multiplyMM(moved, 0, view, 0, trunk, 0)
            moved.copyInto(view)
        }
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, buffers[SHAPE])
        GLES30.glBufferSubData(GLES30.GL_ARRAY_BUFFER, 0, 4 * size, changingBuffer)

        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, shadowFrame[0])
        GLES30.glViewport(0, 0, SHADOW_SIZE, SHADOW_SIZE)
        GLES30.glClear(GLES30.GL_DEPTH_BUFFER_BIT)
        use(shadow, worn)
        draw()

        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, screen[0])
        GLES30.glViewport(0, 0, width, heightPx)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT or GLES30.GL_DEPTH_BUFFER_BIT)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, shadowMap[0])
        use(body, worn)
        val cartoon = cartoon
        GLES30.glUniformMatrix4fv(at("uProjection"), 1, false, projection, 0)
        GLES30.glUniform1i(at("uShadow"), 0)
        GLES30.glUniform1i(at("uStyle"), if (cartoon) 2 else if (heat) 1 else 0)
        if (cartoon) { // the outline is the back of a slightly larger body
            GLES30.glEnable(GLES30.GL_CULL_FACE)
            GLES30.glCullFace(GLES30.GL_FRONT)
            GLES30.glUniform1f(at("uInk"), 0.0016f)
            draw()
            GLES30.glDisable(GLES30.GL_CULL_FACE)
        }
        GLES30.glUniform1f(at("uInk"), 0f)
        draw()
    }

    /** Draws with fewer pixels when the phone manages less than about 30 pictures per second. */
    private fun watchSpeed() {
        val now = System.nanoTime()
        if (pictures++ == 0) since = now
        if (pictures <= 40) return
        val each = (now - since) / 40e6
        pictures = 0
        if (each > 32 && scale > 0.5f) {
            scale -= 0.17f
            coarser(scale)
        }
    }

    private var current = 0

    private fun at(uniform: String) = GLES30.glGetUniformLocation(current, uniform)

    private fun use(program: Int, outfit: Outfit) {
        current = program
        GLES30.glUseProgram(program)
        GLES30.glUniformMatrix4fv(at("uBones"), Bone.entries.size, false, drawnBones, 0)
        GLES30.glUniformMatrix4fv(at("uView"), 1, false, view, 0)
        GLES30.glUniformMatrix4fv(at("uLight"), 1, false, light, 0)
        for ((name, x) in outfit.floats()) when (x.size) {
            2 -> GLES30.glUniform2fv(at(name), 1, x, 0)
            3 -> GLES30.glUniform3fv(at(name), 1, x, 0)
            else -> GLES30.glUniform4fv(at(name), 1, x, 0)
        }
        for ((name, x) in outfit.integers()) {
            if (x.size == 2) GLES30.glUniform2iv(at(name), 1, x, 0) else GLES30.glUniform4iv(at(name), 1, x, 0)
        }
        for (i in 0..8) GLES30.glDisableVertexAttribArray(i)
        attribute("aPosition", SHAPE, 3, GLES30.GL_FLOAT, 4 * Bust.STRIDE, 0)
        attribute("aNormal", SHAPE, 3, GLES30.GL_FLOAT, 4 * Bust.STRIDE, 12)
        attribute("aMoved", SHAPE, 1, GLES30.GL_FLOAT, 4 * Bust.STRIDE, 24)
        attribute("aShade", SHAPE, 1, GLES30.GL_FLOAT, 4 * Bust.STRIDE, 28)
        attribute("aRest", REST, 4, GLES30.GL_FLOAT, 16, 0)
        attribute("aArm", ARM, 1, GLES30.GL_FLOAT, 4, 0)
        attribute("aCloth", SURFACE, 1, GLES30.GL_UNSIGNED_BYTE, 1, 0)
        attribute("aBones", BONES, 4, GLES30.GL_UNSIGNED_BYTE, 4, 0)
        attribute("aWeights", WEIGHTS, 4, GLES30.GL_UNSIGNED_BYTE, 4, 0, normalized = true)
    }

    private fun attribute(name: String, buffer: Int, size: Int, type: Int, stride: Int, offset: Int, normalized: Boolean = false) {
        val at = GLES30.glGetAttribLocation(current, name)
        if (at < 0) return // this program does not need it
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, buffers[buffer])
        GLES30.glEnableVertexAttribArray(at)
        GLES30.glVertexAttribPointer(at, size, type, normalized, stride, offset)
    }

    private fun draw() {
        GLES30.glBindBuffer(GLES30.GL_ELEMENT_ARRAY_BUFFER, buffers[TRIANGLES])
        GLES30.glDrawElements(GLES30.GL_TRIANGLES, Body.triangles.size, GLES30.GL_UNSIGNED_INT, 0)
    }

    private fun upload(buffer: Int, data: Buffer, size: Int) {
        data.position(0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, buffers[buffer])
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, size, data, GLES30.GL_DYNAMIC_DRAW)
    }

    private fun program(name: String): Int {
        val program = GLES30.glCreateProgram()
        for ((type, file) in listOf(GLES30.GL_VERTEX_SHADER to "$name.vert", GLES30.GL_FRAGMENT_SHADER to "$name.frag")) {
            val source = text(file).replace("//#include cut.glsl", text("cut.glsl"))
            val shader = GLES30.glCreateShader(type)
            GLES30.glShaderSource(shader, source)
            GLES30.glCompileShader(shader)
            val ok = IntArray(1)
            GLES30.glGetShaderiv(shader, GLES30.GL_COMPILE_STATUS, ok, 0)
            check(ok[0] != 0) { "shader: $file " + GLES30.glGetShaderInfoLog(shader) }
            GLES30.glAttachShader(program, shader)
        }
        GLES30.glLinkProgram(program)
        val ok = IntArray(1)
        GLES30.glGetProgramiv(program, GLES30.GL_LINK_STATUS, ok, 0)
        check(ok[0] != 0) { "shader: $name " + GLES30.glGetProgramInfoLog(program) }
        return program
    }

    private fun text(file: String) =
        checkNotNull(Body::class.java.getResourceAsStream("/$file")) { "$file is missing" }.use { String(it.readBytes()) }

    private companion object {
        const val DISTANCE = 2f // m from the camera to the body
        const val LIGHT_REACH = 0.62f
        const val SHADOW_SIZE = 2048

        // Places in the list of buffers.
        const val SHAPE = 0
        const val REST = 1
        const val SURFACE = 2
        const val BONES = 3
        const val WEIGHTS = 4
        const val TRIANGLES = 5
        const val ARM = 6

        fun floats(n: Int): FloatBuffer = ByteBuffer.allocateDirect(4 * n).order(ByteOrder.nativeOrder()).asFloatBuffer()
        fun bytes(a: ByteArray): ByteBuffer = ByteBuffer.allocateDirect(a.size).put(a)
    }
}
