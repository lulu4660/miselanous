package com.example.natupydemo

import android.annotation.SuppressLint
import android.content.Context
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import android.view.MotionEvent
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import javax.microedition.khronos.egl.EGL10
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.egl.EGLDisplay
import javax.microedition.khronos.opengles.GL10
import natupy.PointSet

/** The mannequin in 3D. Drag to turn it. */
@SuppressLint("ViewConstructor")
class BustView(context: Context) : GLSurfaceView(context) {
    private val scene = BustRenderer()
    private var lastX = 0f
    private var lastY = 0f

    init {
        setEGLContextClientVersion(2)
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

    fun setShape(bust: Bust) = scene.setShape(bust)

    /** [height] in metres and [turn] in radians are the movement of the whole trunk. */
    fun show(displacement: List<PointSet>, height: Double, turn: Double) {
        scene.show(displacement, height.toFloat(), Math.toDegrees(turn).toFloat())
        requestRender()
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_MOVE) {
            scene.yaw += (event.x - lastX) * 200 / width
            scene.pitch = (scene.pitch + (event.y - lastY) * 200 / width).coerceIn(-60f, 60f)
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
                EGL10.EGL_RENDERABLE_TYPE, 4, // EGL_OPENGL_ES2_BIT
                EGL10.EGL_SAMPLE_BUFFERS, if (samples > 0) 1 else 0, EGL10.EGL_SAMPLES, samples, EGL10.EGL_NONE,
            )
            val found = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            if (egl.eglChooseConfig(display, wanted, found, 1, count) && count[0] > 0) return checkNotNull(found[0])
        }
        error("no suitable OpenGL configuration")
    }
}

private class BustRenderer : GLSurfaceView.Renderer {
    @Volatile var yaw = -30f
    @Volatile var pitch = 5f
    @Volatile var heat = false
    @Volatile var cartoon = false

    // Written by the main thread and read by the GL thread, both under the lock.
    private val lock = Any()
    private var bust: Bust? = null
    private val vertices = FloatArray(Bust.VERTICES * Bust.STRIDE)
    private var ready = false
    private var newRest: FloatArray? = null
    private var height = 0f
    private var turn = 0f

    private val vertexBuffer = floats(vertices.size)
    private val restBuffer = floats(Bust.VERTICES * 3)
    private val indices = Bust.indices()
    private val indexBuffer = ByteBuffer.allocateDirect(2 * indices.size).order(ByteOrder.nativeOrder())
        .asShortBuffer().apply { put(indices); position(0) }

    private var program = 0
    private val projection = FloatArray(16)
    private val view = FloatArray(16)
    private val model = FloatArray(16)
    private val modelView = FloatArray(16)
    private val all = FloatArray(16)

    fun setShape(bust: Bust) = synchronized(lock) {
        this.bust = bust
        ready = false
        newRest = bust.rest
    }

    fun show(displacement: List<PointSet>, height: Float, turn: Float) = synchronized(lock) {
        bust?.fill(displacement, vertices)
        this.height = height
        this.turn = turn
        ready = bust != null
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        program = GLES20.glCreateProgram()
        for ((type, source) in listOf(GLES20.GL_VERTEX_SHADER to VERTEX, GLES20.GL_FRAGMENT_SHADER to FRAGMENT)) {
            val shader = GLES20.glCreateShader(type)
            GLES20.glShaderSource(shader, source)
            GLES20.glCompileShader(shader)
            val ok = IntArray(1)
            GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, ok, 0)
            check(ok[0] != 0) { "shader: " + GLES20.glGetShaderInfoLog(shader) }
            GLES20.glAttachShader(program, shader)
        }
        GLES20.glLinkProgram(program)
        GLES20.glEnable(GLES20.GL_DEPTH_TEST)
        GLES20.glClearColor(0.89f, 0.90f, 0.915f, 1f)
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        GLES20.glViewport(0, 0, width, height)
        // 0.50 m must fit in the height and in the width, seen from 1.6 m.
        val aspect = width.toFloat() / height
        val half = maxOf(0.25f, 0.25f / aspect) * 0.5f / 1.6f
        Matrix.frustumM(projection, 0, -half * aspect, half * aspect, -half, half, 0.5f, 4f)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        // Only copying is done under the lock, so that drawing never holds up the simulation.
        synchronized(lock) {
            if (!ready) return
            newRest?.let {
                restBuffer.position(0)
                restBuffer.put(it)
                newRest = null
            }
            vertexBuffer.position(0)
            vertexBuffer.put(vertices)
            Matrix.setIdentityM(view, 0)
            Matrix.translateM(view, 0, 0f, 0f, -1.6f)
            Matrix.rotateM(view, 0, pitch, 1f, 0f, 0f)
            Matrix.rotateM(view, 0, yaw, 0f, 1f, 0f)
            Matrix.setIdentityM(model, 0)
            Matrix.translateM(model, 0, 0f, height - 0.015f, 0f)
            Matrix.rotateM(model, 0, turn, 0f, 1f, 0f)
            Matrix.multiplyMM(modelView, 0, view, 0, model, 0)
            Matrix.multiplyMM(all, 0, projection, 0, modelView, 0)
        }
        GLES20.glUseProgram(program)
        GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "uAll"), 1, false, all, 0)
        GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "uModelView"), 1, false, modelView, 0)
        GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uHeat"), if (heat) 1f else 0f)
        attribute("aPosition", 3, Bust.STRIDE, 0, vertexBuffer)
        attribute("aNormal", 3, Bust.STRIDE, 3, vertexBuffer)
        attribute("aMoved", 1, Bust.STRIDE, 6, vertexBuffer)
        attribute("aHollow", 1, Bust.STRIDE, 7, vertexBuffer)
        attribute("aRest", 3, 3, 0, restBuffer)
        val cartoon = cartoon
        GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uCartoon"), if (cartoon) 1f else 0f)
        val ink = GLES20.glGetUniformLocation(program, "uInk")
        if (cartoon) { // the outline is the back of a slightly larger body
            GLES20.glEnable(GLES20.GL_CULL_FACE)
            GLES20.glCullFace(GLES20.GL_FRONT)
            GLES20.glUniform1f(ink, 0.0016f)
            GLES20.glDrawElements(GLES20.GL_TRIANGLES, indices.size, GLES20.GL_UNSIGNED_SHORT, indexBuffer)
            GLES20.glDisable(GLES20.GL_CULL_FACE)
        }
        GLES20.glUniform1f(ink, 0f)
        GLES20.glDrawElements(GLES20.GL_TRIANGLES, indices.size, GLES20.GL_UNSIGNED_SHORT, indexBuffer)
    }

    private fun attribute(name: String, size: Int, stride: Int, offset: Int, buffer: FloatBuffer) {
        val at = GLES20.glGetAttribLocation(program, name)
        buffer.position(offset)
        GLES20.glEnableVertexAttribArray(at)
        GLES20.glVertexAttribPointer(at, size, GLES20.GL_FLOAT, false, 4 * stride, buffer)
    }

    private companion object {
        fun floats(n: Int): FloatBuffer = ByteBuffer.allocateDirect(4 * n).order(ByteOrder.nativeOrder()).asFloatBuffer()

        const val VERTEX = """
            uniform mat4 uAll;
            uniform mat4 uModelView;
            uniform float uInk;
            attribute vec3 aPosition;
            attribute vec3 aNormal;
            attribute vec3 aRest;
            attribute float aMoved;
            attribute float aHollow;
            varying vec3 vNormal;
            varying vec3 vRest;
            varying float vMoved;
            varying float vHollow;
            void main() {
                gl_Position = uAll * vec4(aPosition + aNormal * uInk, 1.0);
                vNormal = (uModelView * vec4(aNormal, 0.0)).xyz;
                vRest = aRest;
                vMoved = aMoved;
                vHollow = aHollow;
            }
        """

        // The top is drawn on the standing shape, so the cloth follows the surface.
        const val FRAGMENT = """
            #ifdef GL_FRAGMENT_PRECISION_HIGH
            precision highp float;
            #else
            precision mediump float;
            #endif
            uniform float uHeat;
            uniform float uCartoon;
            uniform float uInk;
            varying vec3 vNormal;
            varying vec3 vRest;
            varying float vMoved;
            varying float vHollow;
            void main() {
                if (uInk > 0.0) {
                    gl_FragColor = vec4(0.13, 0.08, 0.12, 1.0);
                    return;
                }
                float x = abs(vRest.x);
                float y = vRest.y;
                // Distance to the edge of the top, in metres, positive inside.
                float u = x / 0.072;
                float neck = (0.105 + 0.1 * u * u * u * u - y) / sqrt(1.0 + 30.0 * u * u * u * u * u * u);
                float arm = 0.118 + 0.08 * (1.0 - smoothstep(0.03, 0.11, y)) - x;
                float edge = min(min(neck, arm), y + 0.20);
                float top = smoothstep(-0.0005, 0.0005, edge);

                if (uCartoon > 0.5) {
                    vec3 normal = gl_FrontFacing ? normalize(vNormal) : -normalize(vNormal);
                    vec3 sun = vec3(-0.451, 0.551, 0.702);
                    float lit = dot(normal, sun) - 0.55 * vHollow;
                    float bright = smoothstep(0.24, 0.26, lit);
                    float deep = smoothstep(-0.12, -0.10, lit);
                    vec3 fabric = mix(mix(vec3(0.10, 0.17, 0.36), vec3(0.16, 0.28, 0.54), deep), vec3(0.25, 0.44, 0.76), bright);
                    vec3 body = mix(mix(vec3(0.76, 0.47, 0.43), vec3(0.91, 0.65, 0.57), deep), vec3(1.0, 0.86, 0.77), bright);
                    // White trim and ink lines along the edge of the top.
                    fabric = mix(fabric, mix(vec3(0.74, 0.77, 0.88), vec3(0.97), bright), 1.0 - smoothstep(0.0066, 0.0070, edge));
                    vec3 paint = mix(body, fabric, top);
                    float line = min(abs(edge), abs(edge - 0.0070));
                    paint = mix(vec3(0.13, 0.08, 0.12), paint, smoothstep(0.0004, 0.0009, line));
                    gl_FragColor = vec4(paint, 1.0);
                    return;
                }

                // Ribbed cloth, with a plain hem and its seam.
                float rib = sin(atan(vRest.x, vRest.z) * 0.11 / 0.0036 * 6.28318);
                float hem = 1.0 - smoothstep(0.0068, 0.0076, edge);
                float seam = exp(-pow((edge - 0.0076) / 0.0006, 2.0));
                vec3 cloth = vec3(0.040, 0.105, 0.215) * (1.0 + 0.16 * rib * (1.0 - hem)) * (1.0 - 0.45 * seam);
                // Skin, with the contact shadow of the cloth.
                vec3 skin = vec3(0.60, 0.375, 0.27) * (1.0 - 0.45 * exp(-max(-edge, 0.0) / 0.0022));
                vec3 color = mix(skin, cloth, top);

                float h = clamp(vMoved / 0.04, 0.0, 1.0);
                vec3 map = mix(vec3(0.16, 0.28, 0.55), vec3(0.03, 0.46, 0.26), smoothstep(0.0, 0.35, h));
                map = mix(map, vec3(0.90, 0.62, 0.04), smoothstep(0.35, 0.65, h));
                map = mix(map, vec3(0.70, 0.03, 0.02), smoothstep(0.65, 1.0, h));
                color = mix(color, map, uHeat);

                vec3 n = gl_FrontFacing ? normalize(vNormal) : -normalize(vNormal);
                vec3 key = vec3(-0.451, 0.551, 0.702);
                float wrap = 0.12;
                float direct = max(0.0, (dot(n, key) + wrap) / (1.0 + wrap));
                float side = max(0.0, dot(n, vec3(0.81, 0.12, 0.57)));
                float open = 1.0 - 0.75 * vHollow;
                vec3 light = vec3(1.0, 0.96, 0.90) * 1.15 * direct * (1.0 - 0.4 * vHollow)
                    + vec3(0.75, 0.85, 1.0) * 0.20 * side * open
                    + mix(vec3(0.13, 0.115, 0.105), vec3(0.27, 0.30, 0.34), 0.5 + 0.5 * n.y) * open;
                float shine = pow(max(0.0, dot(n, normalize(key + vec3(0.0, 0.0, 1.0)))), 28.0);
                float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
                color = color * light + (0.05 * (1.0 - top) + 0.008) * shine * open + 0.035 * rim * open;
                gl_FragColor = vec4(pow(color, vec3(1.0 / 2.2)), 1.0);
            }
        """
    }
}
