// Cuts the close-fitting top and trousers of body.bin into the clothes that are worn. Shared by all passes.
// Heights are those of the body before posing: 0.53 is the collarbone, 0.15 the waist, 0.05 the hips.
uniform vec4 uNeck;  // neckline: height in front, height at the back, half its width, 1 = V ... 8 = square
uniform vec4 uCut;   // length of the sleeves (negative: none), narrower straps, racer back, height of the hem
uniform vec2 uUnder; // upper end of the trousers, how far inside an opening the skin is still drawn

const int SKIN = 0;
const int TOP = 1;

/** Distance to the neckline, to the sleeve ends or armholes, and to the hem; positive on the cloth. */
vec3 edges(vec3 p, float hole, float arm) {
    float front = smoothstep(-0.03, 0.03, p.z + 0.5 * (p.y - 0.50));
    float u = min(abs(p.x) / uNeck.z, 1.6);
    float bow = pow(u, uNeck.w);
    float slope = 0.11 * uNeck.w * bow / max(u, 0.05) / uNeck.z;
    float neck = (mix(uNeck.y, uNeck.x, front) + 0.11 * bow - p.y) / sqrt(1.0 + slope * slope);
    float racer = uCut.z * (1.0 - front) * smoothstep(0.36, 0.43, p.y) * (1.0 - smoothstep(0.48, 0.56, p.y));
    float side = uCut.x < 0.0 ? hole - uCut.y - racer : uCut.x - arm;
    return vec3(neck, side, p.y - uCut.w);
}

bool cutAway(int surface, vec3 p, vec3 edge, float arm) {
    float inside = min(edge.x, min(edge.y, edge.z));
    if (surface == TOP) return inside < 0.0;
    if (surface == SKIN) return inside > uUnder.y || (p.y < uUnder.x - 0.004 && arm < 0.0);
    return p.y > uUnder.x || edge.z > uUnder.y;
}
