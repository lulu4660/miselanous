package com.example.natupydemo

import natupy.Condition

// The order of these lists is also used in body.frag.
enum class Fabric { RIB, JERSEY, KNIT, FLEECE, DENIM, TECH, NEOPRENE, WOVEN }
enum class Pattern { PLAIN, STRIPES, PANELS, DOTS, CHECKS, BAND, RAGLAN, FLOWERS }
enum class Closure { NONE, BUTTONS, ZIP }

/** A neckline: heights in front and at the back, half its width, and 1 = V to 8 = square. See cut.glsl. */
class Neck(val front: Float, val back: Float, val half: Float, val power: Float) {
    companion object {
        val SCOOP = Neck(0.452f, 0.478f, 0.074f, 4f)
        val CREW = Neck(0.502f, 0.538f, 0.070f, 3f)
        val V = Neck(0.452f, 0.535f, 0.072f, 1.15f)
        val BOAT = Neck(0.500f, 0.515f, 0.100f, 3.5f)
        val SQUARE = Neck(0.455f, 0.470f, 0.086f, 8f)
        val COLLAR = Neck(0.560f, 0.575f, 0.100f, 2f)
        val HIGH = Neck(0.590f, 0.600f, 0.120f, 2f)
    }
}

private const val LONG = 0.475f
private const val SHORT = 0.135f
private const val NO_SLEEVE = -1f

/**
 * A top.
 *
 * @param label its name, from strings.xml
 * @param sleeve length in metres from the shoulder joint, or [NO_SLEEVE]
 * @param hem height of the lower end: 0.27 is under the chest, 0.118 the upper hip, -1 a dress
 * @param ease distance between cloth and body in metres
 * @param drape 0 = follows the body everywhere, 1 = hangs straight down
 * @param narrow how much narrower the straps are, in metres
 * @param racer how far the armholes are cut out at the back, in metres
 * @param bands width of the bands at the neck, at the sleeve ends and at the hem
 */
enum class Top(
    val label: Int,
    val neck: Neck,
    val sleeve: Float,
    val hem: Float,
    val fabric: Fabric,
    val color: Shade,
    val ease: Float = 0f,
    val drape: Float = 0f,
    val narrow: Float = 0f,
    val racer: Float = 0f,
    val bands: Triple<Float, Float, Float> = Triple(0.010f, 0.016f, 0.010f),
    val ribbedBands: Boolean = false,
    val pattern: Pattern = Pattern.PLAIN,
    val second: Shade = Shade.WHITE,
    val closure: Closure = Closure.NONE,
    /** What the model should count with when this is worn. */
    val support: Condition = Condition.NONE,
) {
    TANK(R.string.top_tank, Neck.SCOOP, NO_SLEEVE, 0.118f, Fabric.RIB, Shade.TEAL),
    LOOSE_TANK(R.string.top_loose_tank, Neck.SCOOP, NO_SLEEVE, 0.070f, Fabric.JERSEY, Shade.GREY, 0.005f, 0.75f),
    TEE(R.string.top_tee, Neck.CREW, SHORT, 0.100f, Fabric.JERSEY, Shade.WHITE, 0.001f, 0.25f, bands = Triple(0.014f, 0.016f, 0.018f)),
    LOOSE_TEE(R.string.top_loose_tee, Neck.CREW, 0.170f, 0.050f, Fabric.JERSEY, Shade.BLACK, 0.008f, 0.95f, bands = Triple(0.018f, 0.018f, 0.020f)),
    V_TEE(R.string.top_v_tee, Neck.V, SHORT, 0.095f, Fabric.JERSEY, Shade.BURGUNDY, 0.002f, 0.40f, bands = Triple(0.010f, 0.014f, 0.016f)),
    LONG_TEE(R.string.top_long_tee, Neck.CREW, LONG, 0.090f, Fabric.JERSEY, Shade.OLIVE, 0.001f, 0.30f, bands = Triple(0.014f, 0.016f, 0.018f)),
    BRETON(R.string.top_breton, Neck.BOAT, 0.44f, 0.085f, Fabric.JERSEY, Shade.CREAM, 0.003f, 0.45f, pattern = Pattern.STRIPES, second = Shade.NAVY, bands = Triple(0.010f, 0.012f, 0.014f)),
    RAGLAN(R.string.top_raglan, Neck.CREW, 0.36f, 0.075f, Fabric.JERSEY, Shade.WHITE, 0.004f, 0.60f, pattern = Pattern.RAGLAN, second = Shade.RED, ribbedBands = true, bands = Triple(0.016f, 0.014f, 0f)),
    DOTS(R.string.top_dots, Neck.BOAT, SHORT, 0.100f, Fabric.WOVEN, Shade.NAVY, 0.003f, 0.45f, pattern = Pattern.DOTS),
    TURTLENECK(R.string.top_turtleneck, Neck.HIGH, LONG, 0.090f, Fabric.RIB, Shade.BLACK, 0.001f, 0.15f, bands = Triple(0.030f, 0.030f, 0.030f)),
    SWEATER(R.string.top_sweater, Neck.CREW, LONG, 0.060f, Fabric.KNIT, Shade.CREAM, 0.007f, 0.70f, ribbedBands = true, bands = Triple(0.024f, 0.045f, 0.045f)),
    SWEATSHIRT(R.string.top_sweatshirt, Neck.CREW, LONG, 0.055f, Fabric.FLEECE, Shade.GREY, 0.009f, 0.90f, ribbedBands = true, bands = Triple(0.022f, 0.050f, 0.050f)),
    SHIRT(R.string.top_shirt, Neck.COLLAR, LONG, 0.040f, Fabric.WOVEN, Shade.SKY, 0.006f, 0.80f, closure = Closure.BUTTONS, bands = Triple(0.028f, 0.050f, 0.008f)),
    FLANNEL(R.string.top_flannel, Neck.COLLAR, LONG, 0.035f, Fabric.WOVEN, Shade.RED, 0.008f, 0.90f, pattern = Pattern.CHECKS, second = Shade.BLACK, closure = Closure.BUTTONS, bands = Triple(0.028f, 0.050f, 0.008f)),
    DRESS(R.string.top_dress, Neck.SCOOP, NO_SLEEVE, -1f, Fabric.WOVEN, Shade.NAVY, 0.002f, 0.35f, pattern = Pattern.FLOWERS, second = Shade.PINK),
    KNIT_DRESS(R.string.top_knit_dress, Neck.HIGH, LONG, -1f, Fabric.KNIT, Shade.BURGUNDY, 0.004f, 0.45f, ribbedBands = true, bands = Triple(0.035f, 0.045f, 0f)),
    RUNNING_TEE(R.string.top_running_tee, Neck.CREW, SHORT, 0.085f, Fabric.TECH, Shade.ORANGE, 0.003f, 0.45f, pattern = Pattern.PANELS, second = Shade.BLACK),
    RUNNING_JACKET(R.string.top_running_jacket, Neck.HIGH, LONG, 0.070f, Fabric.TECH, Shade.TEAL, 0.004f, 0.40f, pattern = Pattern.PANELS, second = Shade.BLACK, closure = Closure.ZIP, bands = Triple(0.012f, 0.020f, 0.020f)),
    SPORTS_BRA(R.string.top_sports_bra, Neck(0.462f, 0.470f, 0.076f, 4f), NO_SLEEVE, 0.262f, Fabric.TECH, Shade.BLACK, bands = Triple(0.010f, 0f, 0.032f), support = Condition.SPORTS),
    RACER_BRA(R.string.top_racer_bra, Neck(0.462f, 0.500f, 0.072f, 4f), NO_SLEEVE, 0.250f, Fabric.NEOPRENE, Shade.PURPLE, narrow = 0.004f, racer = 0.042f, bands = Triple(0.008f, 0f, 0.034f), support = Condition.SPORTS),
    HIGH_BRA(R.string.top_high_bra, Neck(0.500f, 0.515f, 0.072f, 3f), NO_SLEEVE, 0.245f, Fabric.TECH, Shade.BLUE, pattern = Pattern.BAND, closure = Closure.ZIP, bands = Triple(0.010f, 0f, 0.030f), support = Condition.SPORTS),
    COTTON_BRA(R.string.top_cotton_bra, Neck.SQUARE, NO_SLEEVE, 0.262f, Fabric.RIB, Shade.GREY, bands = Triple(0.008f, 0f, 0.030f), support = Condition.BRA),
    CAMISOLE(R.string.top_camisole, Neck.SQUARE, NO_SLEEVE, 0.095f, Fabric.JERSEY, Shade.CREAM, 0.001f, 0.20f, narrow = 0.006f, bands = Triple(0.006f, 0f, 0.008f)),
    UNDERSHIRT(R.string.top_undershirt, Neck.SCOOP, NO_SLEEVE, 0.075f, Fabric.RIB, Shade.WHITE, bands = Triple(0.008f, 0f, 0.010f)),
    THERMAL(R.string.top_thermal, Neck.CREW, LONG, 0.080f, Fabric.NEOPRENE, Shade.NAVY, bands = Triple(0.010f, 0.012f, 0.012f)),
}

/** The order is also used in body.frag. */
enum class Trousers(val label: Int, val fabric: Fabric, val color: Shade, val ease: Float = 0f, val drape: Float = 0f) {
    LEGGINGS(R.string.trousers_leggings, Fabric.JERSEY, Shade.BLACK),
    JEANS(R.string.trousers_jeans, Fabric.DENIM, Shade.DENIM, 0.0015f),
    JOGGERS(R.string.trousers_joggers, Fabric.FLEECE, Shade.GREY, 0.007f),
    CHINOS(R.string.trousers_chinos, Fabric.WOVEN, Shade.BEIGE, 0.003f),
    STRIPED(R.string.trousers_striped, Fabric.TECH, Shade.NAVY, 0.001f),
}

/** Colours of the clothes, as on the screen. */
enum class Shade(val label: Int, val rgb: Int) {
    WHITE(R.string.white, 0xE6E5E1),
    CREAM(R.string.cream, 0xDACDB4),
    BEIGE(R.string.beige, 0xA98E6C),
    GREY(R.string.grey, 0x86898D),
    BLACK(R.string.black, 0x2B2C31),
    NAVY(R.string.navy, 0x25345A),
    BLUE(R.string.blue, 0x2F62A8),
    SKY(R.string.sky, 0x9DBBDA),
    DENIM(R.string.denim, 0x3E587C),
    TEAL(R.string.teal, 0x3F7485),
    GREEN(R.string.green, 0x3D7A55),
    OLIVE(R.string.olive, 0x646A42),
    YELLOW(R.string.yellow, 0xDBAA37),
    ORANGE(R.string.orange, 0xD96A34),
    RED(R.string.red, 0xB2353A),
    BURGUNDY(R.string.burgundy, 0x74293B),
    PINK(R.string.pink, 0xD895A4),
    PURPLE(R.string.purple, 0x6A4B8C),
    ;

    /** Red, green and blue as amounts of light, a little weaker because the lamps of the scene are bright. */
    fun light(): FloatArray {
        val c = DoubleArray(3) { Math.pow((rgb shr (16 - 8 * it) and 0xff) / 255.0, 2.2) }
        val grey = 0.3 * c[0] + 0.6 * c[1] + 0.1 * c[2]
        return FloatArray(3) { (0.74 * (0.86 * c[it] + 0.14 * grey)).toFloat() }
    }
}

/** What the body wears. */
data class Outfit(
    val top: Top = Top.TANK,
    val topColor: Shade = top.color,
    val trousers: Trousers = Trousers.LEGGINGS,
    val trousersColor: Shade = trousers.color,
) {
    private val loose = top.ease > 0.002f

    /** The numbers that the shaders need, by the name of the uniform. */
    fun floats(): Map<String, FloatArray> = mapOf(
        "uNeck" to top.neck.run { floatArrayOf(front, back, half, power) },
        "uCut" to floatArrayOf(top.sleeve, top.narrow, top.racer, top.hem),
        "uUnder" to floatArrayOf(0.152f, if (loose) 0.030f else 0.005f),
        "uRims" to top.bands.run { floatArrayOf(first, second, third) },
        "uTopColor" to topColor.light(),
        // Stripes in the colour of the cloth would vanish.
        "uTopSecond" to (if (top.second != topColor) top.second else if (topColor == Shade.WHITE) Shade.BLACK else Shade.WHITE).light(),
        "uLowerColor" to trousersColor.light(),
    )

    fun integers(): Map<String, IntArray> = mapOf(
        "uTop" to intArrayOf(top.fabric.ordinal, top.pattern.ordinal, top.closure.ordinal, if (top.ribbedBands) 1 else 0),
        "uLower" to intArrayOf(trousers.fabric.ordinal, trousers.ordinal),
    )
}
