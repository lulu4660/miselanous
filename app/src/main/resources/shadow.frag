#version 300 es
precision highp float;
in vec4 vRest;
in vec2 vSurface;
//#include cut.glsl
void main() {
    if (cutAway(int(vSurface.y + 0.5), vRest.xyz, edges(vRest.xyz, vRest.w, vSurface.x), vSurface.x)) discard;
}
