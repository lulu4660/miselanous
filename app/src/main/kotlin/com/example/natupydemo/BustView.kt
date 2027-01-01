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
import javax.microedition.khronos.egl.EGLConfig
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
        setEGLConfigChooser(8, 8, 8, 0, 24, 0)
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

private class BustRenderer : GLSurfaceView.Renderer {
    @Volatile var yaw = -30f
    @Volatile var pitch = 5f
    @Volatile var heat = false

    // Written by the main thread and read by the GL thread, both under the lock.
    private val lock = Any()
    private var bust: Bust? = null
    private val vertices = FloatArray(Bust.AROUND * Bust.ROWS * Bust.STRIDE)
    private var ready = false
    private var height = 0f
    private var turn = 0f

    private val vertexBuffer = floats(vertices.size)
    private val restBuffer = floats(Bust.AROUND * Bust.ROWS * 3)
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
        restBuffer.position(0)
        restBuffer.put(bust.rest).position(0)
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
        GLES20.glClearColor(0.953f, 0.957f, 0.965f, 1f)
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        GLES20.glViewport(0, 0, width, height)
        // 0.68 m must fit in the height and 0.46 m in the width, seen from 1.6 m.
        val aspect = width.toFloat() / height
        val half = maxOf(0.34f, 0.23f / aspect) * 0.5f / 1.6f
        Matrix.frustumM(projection, 0, -half * aspect, half * aspect, -half, half, 0.5f, 4f)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        synchronized(lock) {
            if (!ready) return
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
            GLES20.glUseProgram(program)
            GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "uAll"), 1, false, all, 0)
            GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(program, "uModelView"), 1, false, modelView, 0)
            GLES20.glUniform1f(GLES20.glGetUniformLocation(program, "uHeat"), if (heat) 1f else 0f)
            attribute("aPosition", 3, Bust.STRIDE, 0, vertexBuffer)
            attribute("aNormal", 3, Bust.STRIDE, 3, vertexBuffer)
            attribute("aMoved", 1, Bust.STRIDE, 6, vertexBuffer)
            attribute("aRest", 3, 3, 0, restBuffer)
            GLES20.glDrawElements(GLES20.GL_TRIANGLES, indices.size, GLES20.GL_UNSIGNED_SHORT, indexBuffer)
        }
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
            attribute vec3 aPosition;
            attribute vec3 aNormal;
            attribute vec3 aRest;
            attribute float aMoved;
            varying vec3 vNormal;
            varying vec3 vRest;
            varying float vMoved;
            void main() {
                gl_Position = uAll * vec4(aPosition, 1.0);
                vNormal = (uModelView * vec4(aNormal, 0.0)).xyz;
                vRest = aRest;
                vMoved = aMoved;
            }
        """

        // The outline of the top is drawn on the standing shape, so the cloth follows the surface.
        const val FRAGMENT = """
            #ifdef GL_FRAGMENT_PRECISION_HIGH
            precision highp float;
            #else
            precision mediump float;
            #endif
            uniform float uHeat;
            varying vec3 vNormal;
            varying vec3 vRest;
            varying float vMoved;
            void main() {
                float x = abs(vRest.x);
                float y = vRest.y;
                float u = x / 0.072;
                float neck = 0.105 + 0.1 * u * u * u * u;
                float arm = 0.118 + 0.08 * (1.0 - smoothstep(0.03, 0.11, y));
                float top = (1.0 - smoothstep(neck - 0.0008, neck + 0.0008, y))
                    * (1.0 - smoothstep(arm - 0.0008, arm + 0.0008, x))
                    * smoothstep(-0.2008, -0.1992, y);
                vec3 color = mix(vec3(0.80, 0.78, 0.75), vec3(0.18, 0.38, 0.60), top);
                float h = clamp(vMoved / 0.04, 0.0, 1.0);
                vec3 map = mix(vec3(0.45, 0.58, 0.78), vec3(0.15, 0.72, 0.55), smoothstep(0.0, 0.35, h));
                map = mix(map, vec3(0.97, 0.82, 0.20), smoothstep(0.35, 0.65, h));
                map = mix(map, vec3(0.86, 0.16, 0.12), smoothstep(0.65, 1.0, h));
                color = mix(color, map, uHeat);
                vec3 n = gl_FrontFacing ? normalize(vNormal) : -normalize(vNormal);
                float light = 0.32 + 0.10 * n.y + 0.75 * max(0.0, dot(n, vec3(-0.45, 0.55, 0.70)));
                gl_FragColor = vec4(color * light, 1.0);
            }
        """
    }
}
