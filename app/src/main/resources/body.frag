#version 300 es
precision highp float;
precision highp sampler2DShadow;
uniform sampler2DShadow uShadow;
uniform int uStyle; // 0 realistic, 1 map of the displacement, 2 drawn
uniform float uInk;
in vec3 vNormal;
in vec3 vPosition;
in vec3 vShadow;
in vec4 vRest;
in float vMoved;
in vec2 vSurface;
out vec4 oColor;

const vec3 KEY = vec3(-0.4575, 0.5083, 0.7295); // direction of the main light, from the camera
const float HEM = 0.118; // height of the lower edge of the top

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

void main() {
    if (vSurface.y > 0.5 && vRest.w < 0.0 && vRest.y > HEM) discard; // the cloth ends here
    if (uInk > 0.0) {
        oColor = vec4(0.10, 0.07, 0.10, 1.0);
        return;
    }
    vec3 n = normalize(gl_FrontFacing ? vNormal : -vNormal);
    vec3 v = normalize(-vPosition);
    vec3 p = vRest.xyz;
    bool cloth = vSurface.y > 0.5;
    bool top = cloth && p.y > HEM;
    float edge = min(vRest.w, p.y - HEM); // distance to the nearest edge of the top
    float shade = clamp(vSurface.x, 0.0, 1.0);
    float around = atan(p.x, p.z) * 0.13; // metres along the waist, roughly

    if (uStyle == 2) {
        float lit = dot(n, KEY) - 0.25 - 0.55 * smoothstep(0.35, 0.8, shade);
        float bright = min(smoothstep(-0.012, 0.012, lit), smoothstep(0.45, 0.55, sunlight(n)));
        float deep = smoothstep(-0.37, -0.35, lit);
        vec3 paint = mix(mix(vec3(0.76, 0.47, 0.43), vec3(0.91, 0.65, 0.57), deep), vec3(1.0, 0.86, 0.77), bright);
        if (cloth) paint = mix(mix(vec3(0.09, 0.09, 0.14), vec3(0.15, 0.15, 0.22), deep), vec3(0.24, 0.25, 0.35), bright);
        if (top) {
            paint = mix(mix(vec3(0.10, 0.17, 0.36), vec3(0.16, 0.28, 0.54), deep), vec3(0.25, 0.44, 0.76), bright);
            paint = mix(paint, mix(vec3(0.74, 0.77, 0.88), vec3(0.97), bright), 1.0 - smoothstep(0.0086, 0.0090, edge));
            paint = mix(vec3(0.10, 0.07, 0.10), paint, smoothstep(0.0004, 0.0011, min(edge, abs(edge - 0.0088))));
        }
        oColor = vec4(paint, 1.0);
        return;
    }

    vec3 color;
    float rough;
    float f0 = 0.04;
    float fuzz = 0.0;
    vec3 soft = vec3(0.0); // light that goes around the edge of the shadow
    if (!cloth) {
        float patches = cloudy(p * 26.0) - 0.5;
        float fine = noise(p * 900.0) - 0.5;
        color = vec3(0.585, 0.350, 0.245);
        color *= 1.0 + 0.16 * patches + 0.05 * fine;
        color = mix(color, vec3(0.62, 0.31, 0.24), clamp(0.25 + 1.3 * (cloudy(p * 11.0 + 5.0) - 0.5), 0.0, 1.0) * 0.35);
        float hand = smoothstep(0.40, 0.47, abs(p.x));
        color = mix(color, vec3(0.62, 0.33, 0.26), 0.35 * hand);
        color *= 1.0 - 0.5 * exp(-max(vRest.w, 0.0) / 0.0030); // contact with the cloth
        n = relief(n, 0.00006 * noise(p * 1400.0) + 0.00022 * cloudy(p * 190.0));
        rough = 0.46 + 0.10 * patches;
        f0 = 0.028;
        soft = vec3(0.36, 0.14, 0.09);
    } else if (top) {
        float ribs = around / 0.0042;
        float rib = sin(6.2832 * ribs);
        float hem = 1.0 - smoothstep(0.0100, 0.0106, edge);
        float seen = visible(ribs) * (1.0 - hem);
        float heather = noise(vec3(p.x * 700.0, p.y * 160.0, p.z * 700.0)) - 0.5;
        // Folds where the cloth is pulled from the armpit, and where it gathers at the waist.
        vec2 arm = vec2(abs(p.x) - 0.150, p.y - 0.392);
        float reach = length(arm);
        float pull = sin(atan(arm.y, arm.x) * 15.0 + 3.0 * noise(p * 30.0)) * smoothstep(0.014, 0.035, reach) * smoothstep(0.10, 0.04, reach);
        float gather = noise(vec3(p.x * 9.0 + 3.0, p.y * 62.0 + abs(p.x) * 70.0, p.z * 9.0)) * smoothstep(0.135, 0.165, p.y) * smoothstep(0.265, 0.215, p.y);
        float bulge = 0.0011 * (1.0 - pow(abs(edge / 0.0053 - 1.0), 4.0)) * hem;
        n = relief(n, 0.00016 * rib * seen + 0.00030 * pull + 0.0017 * gather + bulge + 0.00005 * heather);
        float stitch = smoothstep(0.35, 0.65, abs(fract((around * 1.3 + p.y) / 0.0036) - 0.5) * 2.0);
        float seam = exp(-pow((edge - 0.0092) / 0.00045, 2.0)) * stitch;
        color = vec3(0.060, 0.150, 0.215) * (1.0 + 0.30 * heather + 0.14 * rib * seen);
        color *= 1.0 - 0.45 * exp(-pow((edge - 0.0108) / 0.0007, 2.0));
        color = mix(color, vec3(0.20, 0.34, 0.42), 0.55 * seam);
        rough = 0.85;
        fuzz = 0.10;
        soft = vec3(0.05);
    } else {
        float knit = noise(vec3(p.x * 1100.0, p.y * 500.0, p.z * 1100.0)) - 0.5;
        float side = abs(p.z + 0.005 + 0.10 * (p.y - HEM));
        float line = exp(-pow(side / 0.0010, 2.0)) * step(0.07, abs(p.x));
        float crease = noise(vec3(p.x * 20.0, p.y * 90.0, p.z * 20.0)) * smoothstep(0.06, 0.02, abs(p.y - 0.005)) * smoothstep(0.09, 0.0, abs(p.x));
        n = relief(n, 0.00005 * knit - 0.0006 * line + 0.0009 * crease);
        color = vec3(0.030, 0.032, 0.040) * (1.0 + 0.35 * knit) * (1.0 - 0.45 * line);
        color *= 1.0 - 0.65 * exp(-max(HEM - p.y, 0.0) / 0.0040); // shadow of the hem
        rough = 0.80;
        f0 = 0.025;
        fuzz = 0.03;
        soft = vec3(0.04);
    }

    if (uStyle == 1) {
        float h = clamp(vMoved / 0.04, 0.0, 1.0);
        color = mix(vec3(0.13, 0.24, 0.50), vec3(0.03, 0.46, 0.26), smoothstep(0.0, 0.35, h));
        color = mix(color, vec3(0.90, 0.62, 0.04), smoothstep(0.35, 0.65, h));
        color = mix(color, vec3(0.70, 0.03, 0.02), smoothstep(0.65, 1.0, h));
        fuzz = 0.0;
        rough = 0.6;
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
    vec3 shine = vec3(1.0, 0.96, 0.90) * 1.28 * 3.1416 * gloss(n, KEY, v, rough, f0) * sun
        + vec3(0.9, 0.95, 1.0) * 0.9 * gloss(n, normalize(back), v, rough, f0) * open;
    float rim = pow(1.0 - max(dot(n, v), 0.0), 3.0);
    vec3 result = color * light + shine + fuzz * rim * open * (0.4 + key);
    oColor = vec4(film(result), 1.0);
}
