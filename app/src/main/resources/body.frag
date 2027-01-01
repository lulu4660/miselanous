#version 300 es
precision highp float;
precision highp sampler2DShadow;
uniform sampler2DShadow uShadow;
uniform int uStyle; // 0 realistic, 1 map of the displacement, 2 drawn
uniform float uInk;
uniform vec3 uRims;      // width of the bands at the neck and armholes, at the sleeve ends, at the hem
uniform ivec4 uTop;      // fabric, pattern, closure, 1 = ribbed bands
uniform vec3 uTopColor;
uniform vec3 uTopSecond;
uniform ivec2 uLower;    // fabric and kind of trousers
uniform vec3 uLowerColor;
in vec3 vNormal;
in vec3 vPosition;
in vec3 vShadow;
in vec4 vRest;
in float vMoved;
in vec3 vSurface;
out vec4 oColor;

//#include cut.glsl

const vec3 KEY = vec3(-0.4575, 0.5083, 0.7295); // direction of the main light, from the camera

/** From 1 below a to 0 above b. */
float fall(float a, float b, float x) {
    return 1.0 - smoothstep(a, b, x);
}

float hash(vec3 p) {
    p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
    vec3 i = floor(x);
    vec3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
        mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float cloudy(vec3 p) {
    return 0.5 * noise(p) + 0.3 * noise(2.1 * p + 7.0) + 0.2 * noise(4.3 * p + 3.0);
}

/** How much of a pattern with this many periods per unit can be drawn at this distance. */
float visible(float coordinate) {
    return 1.0 - smoothstep(0.25, 0.6, fwidth(coordinate));
}

/** Tilts a normal by a relief given in metres, whatever the mesh. */
vec3 relief(vec3 n, float height) {
    vec3 dx = dFdx(vPosition);
    vec3 dy = dFdy(vPosition);
    vec3 rx = cross(dy, n);
    vec3 ry = cross(n, dx);
    float det = dot(dx, rx);
    vec3 slope = sign(det) * (dFdx(height) * rx + dFdy(height) * ry);
    return normalize(abs(det) * n - slope);
}

float sunlight(vec3 n) {
    if (vShadow.z > 1.0) return 1.0;
    float turn = 6.2832 * hash(vec3(gl_FragCoord.xy, 1.0));
    float bias = 0.0012 + 0.003 * (1.0 - max(0.0, dot(n, KEY)));
    float sum = 0.0;
    for (int i = 0; i < 12; i++) {
        float r = sqrt((float(i) + 0.5) / 12.0) * 0.0065;
        float a = turn + float(i) * 2.39996;
        sum += texture(uShadow, vec3(vShadow.xy + r * vec2(cos(a), sin(a)), vShadow.z - bias));
    }
    return sum / 12.0;
}

float gloss(vec3 n, vec3 l, vec3 v, float rough, float f0) {
    vec3 h = normalize(l + v);
    float a = rough * rough;
    float nh = max(dot(n, h), 0.0);
    float nl = max(dot(n, l), 0.0);
    float nv = max(dot(n, v), 0.05);
    float d = nh * nh * (a * a - 1.0) + 1.0;
    float k = 0.5 * a;
    float g = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
    return a * a / (3.1416 * d * d) * g * (f0 + (1.0 - f0) * pow(1.0 - max(dot(h, v), 0.0), 5.0)) * nl;
}

vec3 film(vec3 x) {
    x *= 0.92;
    return pow(clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0), vec3(1.0 / 2.2));
}

// Fabrics, patterns, closures and trousers, in the order of Outfit.kt.
const int RIB = 0, JERSEY = 1, KNIT = 2, FLEECE = 3, DENIM = 4, TECH = 5, NEOPRENE = 6, WOVEN = 7;
const int STRIPES = 1, PANELS = 2, DOTS = 3, CHECKS = 4, BAND = 5, RAGLAN = 6, FLOWERS = 7;
const int BUTTONS = 1, ZIP = 2;
const int LEGGINGS = 0, JEANS = 1, JOGGERS = 2, CHINOS = 3, STRIPED = 4;

struct Cloth {
    vec3 color;
    float height; // relief in metres
    float rough;
    float f0;
    float fuzz;
};

float line(float distance, float width) {
    return exp(-pow(distance / width, 2.0));
}

/** What the yarn looks like. q is the place on the cloth in metres, across and along. */
Cloth weave(int fabric, vec3 color, vec2 q, vec3 p) {
    Cloth c = Cloth(color, 0.0, 0.85, 0.04, 0.08);
    float fine = noise(vec3(q * 900.0, p.z * 90.0)) - 0.5;
    if (fabric == RIB) {
        float ribs = q.x / 0.0042;
        float rib = sin(6.2832 * ribs) * visible(ribs);
        c.height = 0.00016 * rib;
        c.color *= 1.0 + 0.14 * rib + 0.22 * (noise(vec3(q.x * 700.0, q.y * 160.0, 1.0)) - 0.5);
    } else if (fabric == JERSEY) {
        float wale = q.x / 0.0016;
        c.height = 0.00002 * sin(6.2832 * wale) * visible(wale) + 0.00003 * fine;
        c.color *= 1.0 + 0.14 * fine + 0.06 * sin(6.2832 * wale) * visible(wale);
        c.fuzz = 0.06;
    } else if (fabric == KNIT) {
        vec2 s = vec2(q.x / 0.0072, q.y / 0.0058);
        float side = abs(fract(s.x) - 0.5) * 2.0;
        float yarn = abs(sin(3.1416 * (s.y + 0.55 * side)));
        float stitch = sqrt(yarn) * (1.0 - pow(abs(side * 2.0 - 1.0), 3.0) * 0.6) * visible(s.x) * visible(s.y);
        c.height = 0.0011 * stitch;
        c.color *= 0.62 + 0.52 * stitch + 0.25 * fine + 0.20 * (1.0 - visible(s.x));
        c.rough = 0.95;
        c.fuzz = 0.16;
    } else if (fabric == FLEECE) {
        float nap = cloudy(vec3(q * 260.0, 2.0)) - 0.5;
        c.height = 0.00010 * nap;
        c.color *= 1.0 + 0.16 * nap + 0.10 * fine;
        c.rough = 0.95;
        c.fuzz = 0.14;
    } else if (fabric == DENIM) {
        float twill = (q.x + q.y) / 0.0013;
        float thread = sin(6.2832 * twill) * visible(twill);
        float worn = smoothstep(0.35, 0.75, cloudy(p * vec3(14.0, 9.0, 14.0)));
        c.color = mix(color, color * 1.9 + 0.05, 0.38 * worn + 0.10 * thread + 0.25 * (noise(vec3(q.x * 500.0, q.y * 60.0, 4.0)) - 0.5));
        c.height = 0.00003 * thread;
        c.fuzz = 0.03;
    } else if (fabric == TECH) {
        vec2 s = q / 0.0034;
        s.x += 0.5 * mod(floor(s.y), 2.0);
        float hole = fall(0.16, 0.30, length(fract(s) - 0.5)) * visible(s.x) * visible(s.y);
        c.height = -0.00012 * hole;
        c.color *= 1.0 - 0.45 * hole + 0.06 * fine;
        c.rough = 0.72;
        c.f0 = 0.03;
        c.fuzz = 0.04;
    } else if (fabric == NEOPRENE) {
        c.height = 0.000015 * fine;
        c.color *= 1.0 + 0.05 * fine;
        c.rough = 0.78;
        c.f0 = 0.03;
        c.fuzz = 0.04;
    } else {
        vec2 s = q / 0.0011;
        float seen = visible(s.x) * visible(s.y);
        c.height = 0.00002 * sin(6.2832 * s.x) * sin(6.2832 * s.y) * seen;
        c.color *= 1.0 + 0.07 * sin(6.2832 * s.x) * sin(6.2832 * s.y) * seen + 0.08 * fine;
        c.rough = 0.75;
        c.fuzz = 0.04;
    }
    return c;
}

vec3 printed(int pattern, vec2 q, vec3 p, float hole) {
    vec3 a = uTopColor;
    vec3 b = uTopSecond;
    float blur = fwidth(q.y) + 0.0002;
    if (pattern == STRIPES) {
        float s = abs(fract(q.y / 0.030) - 0.5) * 0.030;
        return mix(a, b, smoothstep(-blur, blur, s - 0.0095));
    }
    if (pattern == PANELS) {
        float side = 0.026 + 0.9 * (p.y - 0.28) * (p.y - 0.28) - abs(p.z + 0.01) - step(0.44, p.y);
        return hole < 0.0 ? a : mix(a, b, smoothstep(-blur, blur, side) * step(0.05, abs(p.x)));
    }
    if (pattern == DOTS) {
        vec2 s = q / 0.021;
        s.x += 0.5 * mod(floor(s.y), 2.0);
        return mix(a, b, fall(0.0030 - blur, 0.0030 + blur, length(fract(s) - 0.5) * 0.021));
    }
    if (pattern == CHECKS) {
        vec2 s = step(0.5, fract(q / 0.046));
        vec2 thin = vec2(1.0) - smoothstep(0.0, 0.0012, abs(fract(q / 0.046 + 0.25) - 0.5) * 0.046);
        return mix(mix(a, b, 0.5 * (s.x + s.y)), vec3(0.75, 0.70, 0.60), 0.35 * max(thin.x, thin.y));
    }
    if (pattern == BAND) {
        float s = abs(p.y - 0.400) - 0.026;
        return mix(a, b, fall(-blur, blur, s));
    }
    if (pattern == RAGLAN) return mix(a, b, fall(-blur, blur, hole));
    if (pattern == FLOWERS) {
        vec2 s = q / 0.030;
        vec2 cell = floor(s);
        vec2 to = fract(s) - 0.5 - 0.22 * (vec2(hash(vec3(cell, 1.0)), hash(vec3(cell, 2.0))) * 2.0 - 1.0);
        float size = 0.20 + 0.10 * hash(vec3(cell, 3.0));
        float petals = size * (0.72 + 0.28 * cos(5.0 * atan(to.y, to.x) + 6.0 * hash(vec3(cell, 4.0))));
        float d = length(to);
        float w = fwidth(s.y) + 0.01;
        vec3 flower = mix(b, vec3(0.80, 0.52, 0.08), fall(0.06 - w, 0.06 + w, d));
        return mix(a, flower, fall(petals - w, petals + w, d) * step(0.25, hash(vec3(cell, 5.0))));
    }
    return a;
}

/** The top: cloth, bands at the openings, seams, folds and what closes it. */
Cloth upper(vec3 p, vec3 edge, float hole, float arm, out float border) {
    // Across and along the cloth; on a sleeve, around and along the arm.
    vec3 axis = vec3(0.666, -0.746, 0.0);
    vec3 from = vec3(abs(p.x), p.yz) - vec3(0.170, 0.502, -0.019);
    bool sleeve = uCut.x > 0.0 && hole < 0.0;
    vec2 q = sleeve ? vec2(atan(from.x * 0.746 + from.y * 0.666, from.z) * 0.052, 0.45 - arm) : vec2(atan(p.x, p.z) * 0.13, p.y);

    Cloth c = weave(uTop.x, printed(uTop.y, q, p, hole), q, p);

    // Bands.
    vec3 width = vec3(uRims.x, uCut.x > 0.0 ? uRims.y : uRims.x, uRims.z);
    vec3 depth = edge / max(width, vec3(0.0001));
    int nearest = depth.x < depth.y && depth.x < depth.z ? 0 : depth.y < depth.z ? 1 : 2;
    float d = edge[nearest];
    float w = width[nearest];
    border = min(d, abs(d - w));
    if (uTop.z == ZIP || uTop.z == BUTTONS) border = min(border, p.z > 0.0 ? abs(abs(p.x) - (uTop.z == ZIP ? 0.004 : 0.015)) : 1.0);
    if (w > 0.0005) {
        float band = 1.0 - smoothstep(w, w + 0.0006, d);
        if (uTop.w == 1) {
            float along = nearest == 0 ? atan(p.x, p.z + 0.02) * 0.075 : q.x;
            float ribs = along / 0.0052;
            float rib = sin(6.2832 * ribs) * visible(ribs);
            c.height = mix(c.height, 0.0005 * rib + 0.0004, band);
            c.color = mix(c.color, (uTop.y == RAGLAN || uTop.y == STRIPES ? uTopSecond : uTopColor) * (0.92 + 0.22 * rib), band);
        } else {
            float plain = 0.0011 * (1.0 - pow(abs(d / (0.5 * w) - 1.0), 4.0));
            c.height = mix(c.height, plain, band);
            float stitch = smoothstep(0.35, 0.65, abs(fract((q.x * 1.3 + q.y) / 0.0036) - 0.5) * 2.0);
            c.color = mix(c.color, c.color * 1.5 + 0.06, 0.5 * line(d - w + 0.0012, 0.00045) * stitch);
        }
        c.color *= 1.0 - 0.45 * line(d - w - 0.0006, 0.0008);
    }
    if (uCut.x > 0.0) { // the seam of the sleeve
        float seam = line(hole, 0.0010);
        c.height -= 0.0007 * seam;
        c.color *= 1.0 - 0.35 * seam;
    }

    // Folds: pulled from the armpit, gathered at the waist, bunched in the elbow.
    float soft = uTop.x == KNIT || uTop.x == NEOPRENE ? 0.5 : 1.0;
    vec2 pit = vec2(abs(p.x) - 0.150, p.y - 0.392);
    float reach = length(pit);
    c.height += soft * 0.00032 * sin(atan(pit.y, pit.x) * 15.0 + 3.0 * noise(p * 30.0)) * smoothstep(0.014, 0.035, reach) * fall(0.04, 0.10, reach);
    float gather = noise(vec3(p.x * 13.0 + 3.0, p.y * 58.0 + 26.0 * p.x + 7.0 * noise(p * 9.0), p.z * 13.0));
    c.height += soft * 0.0017 * gather * smoothstep(0.135, 0.165, p.y) * fall(0.215, 0.265, p.y) * smoothstep(0.0, 0.03, edge.z);
    if (sleeve) {
        float bunch = noise(vec3(q.x * 26.0, arm * 75.0 + 30.0 * q.x, 3.0));
        c.height += soft * 0.0024 * bunch * (line(arm - 0.245, 0.050) + 0.35 * smoothstep(0.02, 0.10, arm)) * smoothstep(0.0, 0.05, edge.y);
    }

    if (p.z > 0.0 && abs(p.x) < 0.05 && hole > 0.0) {
        float x = abs(p.x);
        if (uTop.z == BUTTONS) {
            c.height += 0.0007 * fall(0.0148, 0.0156, x);
            c.color *= 1.0 - 0.35 * line(x - 0.0156, 0.0007);
            vec2 b = vec2(p.x, (fract((p.y - 0.045) / 0.072) - 0.5) * 0.072);
            float r = length(b);
            float disc = fall(0.0056, 0.0062, r);
            float holes = fall(0.0007, 0.0011, length(abs(b) - 0.0014));
            c.height += 0.0016 * disc * (1.0 - 0.35 * fall(0.0036, 0.0046, r));
            c.color = mix(c.color * (1.0 - 0.5 * line(r - 0.0066, 0.0012)), vec3(0.72, 0.70, 0.66) * (1.0 - 0.8 * holes), disc);
            c.rough = mix(c.rough, 0.30, disc);
        } else if (uTop.z == ZIP) {
            float tape = fall(0.0070, 0.0078, x);
            float teeth = fall(0.0018, 0.0024, x);
            float tooth = smoothstep(0.2, 0.5, abs(fract(p.y / 0.0032 + (p.x > 0.0 ? 0.5 : 0.0)) - 0.5));
            c.height += -0.0008 * tape + 0.0016 * teeth * tooth;
            c.color = mix(mix(c.color, vec3(0.03), tape), vec3(0.42, 0.43, 0.45) * (0.4 + 0.6 * tooth), teeth);
            c.rough = mix(c.rough, 0.28, teeth);
            c.f0 = mix(c.f0, 0.35, teeth);
        }
    }
    return c;
}

/** The trousers, seen from the hem of the top down to the thighs. */
Cloth lower(vec3 p, out float border) {
    float around = atan(p.x, p.z) * 0.13;
    Cloth c = weave(uLower.x, uLowerColor, vec2(around, p.y), p);
    float x = abs(around);
    bool front = p.z > -0.005;
    float side = abs(p.z + 0.005 + 0.10 * (p.y - 0.118)) + step(abs(p.x), 0.07);
    border = side;
    c.height -= 0.0006 * line(side, 0.0010);
    c.color *= 1.0 - 0.45 * line(side, 0.0010);
    c.height += 0.0009 * noise(vec3(p.x * 20.0, p.y * 90.0, p.z * 20.0)) * fall(0.02, 0.06, abs(p.y - 0.005)) * fall(0.0, 0.09, abs(p.x));
    // The waistband, seen when the top is short.
    float band = uUnder.x - p.y;
    float wide = 0.034;
    float on = 1.0 - smoothstep(wide, wide + 0.0006, band);
    if (uLower.y == JOGGERS) {
        float rib = sin(6.2832 * around / 0.0056) * visible(around / 0.0056);
        c.height = mix(c.height, 0.0008 + 0.0007 * rib, on);
        c.color *= 1.0 + 0.10 * rib * on;
    } else {
        c.height += 0.0007 * on;
    }
    c.color *= 1.0 - 0.40 * line(band - wide - 0.0006, 0.0009);
    border = min(border, min(band, abs(band - wide)));
    if (uLower.y == JEANS || uLower.y == CHINOS) {
        float r = length(vec2(around, band - 0.5 * wide));
        float stud = front ? fall(0.0076, 0.0082, r) : 0.0;
        c.color = mix(c.color, uLower.y == JEANS ? vec3(0.42, 0.30, 0.16) : vec3(0.20, 0.15, 0.10), stud);
        c.height += 0.0018 * stud * (1.0 - 0.3 * fall(0.0045, 0.0055, r));
        c.rough = mix(c.rough, 0.35, stud);
        if (uLower.y == JEANS) c.f0 = mix(c.f0, 0.30, stud);
        float loop = abs(x - 0.105) - 0.0052;
        c.height += 0.0012 * fall(-0.0006, 0.0006, loop) * on;
        c.color *= 1.0 - 0.35 * line(loop, 0.0009) * on;
    }
    if (on > 0.5) return c;
    if (uLower.y == LEGGINGS) return c;
    if (uLower.y == STRIPED) {
        float stripe = abs(p.z + 0.005) + step(abs(p.x), 0.07) - 0.014;
        c.color = mix(c.color, vec3(0.78), fall(-0.0006, 0.0006, stripe) * smoothstep(-0.006, -0.0054, -abs(stripe + 0.007)));
        return c;
    }
    vec3 thread = uLower.y == JEANS ? vec3(0.50, 0.26, 0.07) : c.color * 1.5;
    float seam = 1.0;
    if (front) {
        // Pocket openings and the fly.
        float pocket = uLower.y == JEANS
            ? length(vec2(x - 0.175, p.y - 0.135)) - 0.082
            : (x - 0.118 - 0.42 * (0.118 - p.y)) * 0.92 + (p.y < -0.02 ? 1.0 : 0.0);
        seam = min(seam, abs(pocket));
        if (uLower.y != JOGGERS) {
            float fly = p.y > 0.025 ? abs(around - 0.021) : abs(length(vec2(around, p.y - 0.025)) - 0.021) + step(around, 0.0);
            seam = min(seam, fly);
            c.color *= 1.0 - 0.4 * line(around, 0.0008) * step(0.0, p.y);
        }
    } else {
        // Patch pockets and the yoke.
        vec2 b = abs(vec2(abs(p.x) - 0.083, p.y - 0.012 + 0.10 * abs(abs(p.x) - 0.083))) - vec2(0.036, 0.042);
        float sewn = max(b.x, b.y);
        if (uLower.y == JEANS) {
            seam = min(seam, abs(sewn));
            seam = min(seam, abs(p.y - 0.078 - 0.16 * abs(p.x)));
            c.height += 0.0009 * fall(-0.0008, 0.0008, sewn);
        } else {
            seam = min(seam, max(abs(p.y - 0.052), abs(abs(p.x) - 0.080) - 0.034));
        }
    }
    border = min(border, seam);
    float dash = smoothstep(0.30, 0.55, abs(fract((around + p.y) / 0.0042) - 0.5) * 2.0);
    c.height -= 0.0005 * line(seam, 0.0010);
    c.color *= 1.0 - 0.40 * line(seam, 0.0009);
    c.color = mix(c.color, thread, 0.8 * line(seam - 0.0022, 0.0006) * dash);
    if (uLower.y == JOGGERS && p.z > 0.0) { // the drawstring
        float cord = abs(abs(p.x + 0.004 * sin(p.y * 60.0)) - 0.011) + (p.y < 0.035 ? 1.0 : 0.0);
        float on = fall(0.0026, 0.0034, cord);
        c.height += 0.0022 * on * sqrt(max(0.0, 1.0 - pow(cord / 0.0034, 2.0)));
        c.color = mix(c.color * (1.0 - 0.4 * line(cord - 0.0042, 0.0012)), vec3(0.62, 0.61, 0.58), on);
    }
    return c;
}

void main() {
    vec3 p = vRest.xyz;
    int surface = int(vSurface.y + 0.5);
    float arm = vSurface.z;
    vec3 edge = edges(p, vRest.w, arm);
    if (cutAway(surface, p, edge, arm)) discard;
    if (uInk > 0.0) {
        oColor = vec4(0.10, 0.07, 0.10, 1.0);
        return;
    }
    vec3 n = normalize(gl_FrontFacing ? vNormal : -vNormal);
    vec3 v = normalize(-vPosition);
    float shade = clamp(vSurface.x, 0.0, 1.0);
    float opening = min(edge.x, min(edge.y, edge.z)); // below 0: outside the top, by how much

    Cloth cloth;
    float border = 1.0;
    vec3 soft = vec3(0.05); // light that goes around the edge of the shadow
    if (surface == SKIN) {
        float patches = cloudy(p * 26.0) - 0.5;
        float fine = noise(p * 900.0) - 0.5;
        vec3 color = vec3(0.585, 0.350, 0.245) * (1.0 + 0.16 * patches + 0.05 * fine);
        color = mix(color, vec3(0.62, 0.31, 0.24), clamp(0.25 + 1.3 * (cloudy(p * 11.0 + 5.0) - 0.5), 0.0, 1.0) * 0.35);
        color = mix(color, vec3(0.62, 0.33, 0.26), 0.35 * smoothstep(0.40, 0.47, abs(p.x)));
        float near = min(max(-opening, 0.0), arm < 0.0 ? max(p.y - uUnder.x, 0.0) : 1.0);
        color *= 1.0 - 0.5 * exp(-near / 0.0030); // contact with the cloth
        if (opening > 0.0) color *= 0.6;
        cloth = Cloth(color, 0.00006 * noise(p * 1400.0) + 0.00022 * cloudy(p * 190.0), 0.46 + 0.10 * patches, 0.028, 0.0);
        soft = vec3(0.36, 0.14, 0.09);
    } else if (surface == TOP) {
        cloth = upper(p, edge, vRest.w, arm, border);
    } else {
        cloth = lower(p, border);
        cloth.color *= 1.0 - 0.65 * exp(-max(-edge.z, 0.0) / 0.0040); // shadow of the hem
    }
    if (!gl_FrontFacing) cloth.color *= 0.35; // the inside of a garment

    if (uStyle == 2) {
        float lit = dot(n, KEY) - 0.25 - 0.55 * smoothstep(0.35, 0.8, shade);
        float bright = min(smoothstep(-0.012, 0.012, lit), smoothstep(0.45, 0.55, sunlight(n)));
        float deep = smoothstep(-0.37, -0.35, lit);
        vec3 paint = mix(mix(vec3(0.76, 0.47, 0.43), vec3(0.91, 0.65, 0.57), deep), vec3(1.0, 0.86, 0.77), bright);
        if (surface != SKIN) {
            vec3 plain = pow(surface == TOP ? printed(uTop.y, vec2(atan(p.x, p.z) * 0.13, vRest.w < 0.0 && uCut.x > 0.0 ? 0.45 - arm : p.y), p, vRest.w) : uLowerColor, vec3(1.0 / 2.2));
            plain = mix(vec3(dot(plain, vec3(0.333))), plain, 1.2);
            paint = plain * mix(mix(vec3(0.42, 0.42, 0.55), vec3(0.66, 0.66, 0.78), deep), vec3(1.06), bright);
            if (!gl_FrontFacing) paint *= 0.5;
            paint = mix(vec3(0.10, 0.07, 0.10), paint, smoothstep(0.0003, 0.0010, border));
        }
        oColor = vec4(paint, 1.0);
        return;
    }

    n = relief(n, cloth.height);
    vec3 color = cloth.color;
    if (uStyle == 1) {
        float h = clamp(vMoved / 0.04, 0.0, 1.0);
        color = mix(vec3(0.13, 0.24, 0.50), vec3(0.03, 0.46, 0.26), smoothstep(0.0, 0.35, h));
        color = mix(color, vec3(0.90, 0.62, 0.04), smoothstep(0.35, 0.65, h));
        color = mix(color, vec3(0.70, 0.03, 0.02), smoothstep(0.65, 1.0, h));
        cloth.fuzz = 0.0;
        cloth.rough = 0.6;
        cloth.f0 = 0.04;
    }

    float open = 1.0 - shade;
    float sun = sunlight(n);
    float facing = dot(n, KEY);
    vec3 key = clamp((facing + soft) / (1.0 + soft), 0.0, 1.0) * mix(vec3(sun), sqrt(vec3(sun)), soft * 2.0);
    vec3 fill = vec3(0.82, 0.10, 0.56);
    vec3 back = vec3(0.55, 0.45, -0.70);
    vec3 light = vec3(1.0, 0.95, 0.88) * 1.28 * key
        + vec3(0.62, 0.74, 0.95) * 0.20 * max(0.0, 0.25 + 0.75 * dot(n, fill)) * open
        + vec3(0.95, 0.97, 1.0) * 0.32 * max(0.0, dot(n, back)) * open
        + mix(vec3(0.15, 0.125, 0.115), vec3(0.29, 0.32, 0.36), 0.5 + 0.5 * n.y) * mix(vec3(open * open), vec3(open), soft * 2.0);
    vec3 shine = vec3(1.0, 0.96, 0.90) * 1.28 * 3.1416 * gloss(n, KEY, v, cloth.rough, cloth.f0) * sun
        + vec3(0.9, 0.95, 1.0) * 0.9 * gloss(n, normalize(back), v, cloth.rough, cloth.f0) * open;
    float rim = pow(1.0 - max(dot(n, v), 0.0), 3.0);
    vec3 result = color * light + shine + cloth.fuzz * mix(vec3(1.0), color, 0.6) * rim * open * (0.4 + key);
    oColor = vec4(film(result), 1.0);
}
