#version 300 es
uniform mat4 uBones[11];
uniform mat4 uView;
uniform mat4 uLight;
in vec3 aPosition;
in vec4 aRest;
in float aArm;
in float aCloth;
in vec4 aBones;
in vec4 aWeights;
out vec4 vRest;
out vec2 vSurface;
void main() {
    mat4 bone = uBones[int(aBones.x)] * aWeights.x + uBones[int(aBones.y)] * aWeights.y
        + uBones[int(aBones.z)] * aWeights.z + uBones[int(aBones.w)] * aWeights.w;
    gl_Position = uLight * uView * bone * vec4(aPosition, 1.0);
    vRest = aRest;
    vSurface = vec2(aArm, aCloth);
}
