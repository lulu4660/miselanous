#version 300 es
// Position and normal are those of the resting pose; the bones then move arms and legs.
uniform mat4 uBones[11];
uniform mat4 uView;
uniform mat4 uProjection;
uniform mat4 uLight;
uniform float uInk;
in vec3 aPosition;
in vec3 aNormal;
in float aMoved;  // displacement in metres
in vec4 aRest;    // place on the body before posing, distance to the edge of the top
in float aShade;  // how little light gets there
in float aCloth;  // 1 on cloth, 0 on skin
in vec4 aBones;
in vec4 aWeights;
out vec3 vNormal;
out vec3 vPosition;
out vec3 vShadow;
out vec4 vRest;
out float vMoved;
out vec2 vSurface;
void main() {
    mat4 bone = uBones[int(aBones.x)] * aWeights.x + uBones[int(aBones.y)] * aWeights.y
        + uBones[int(aBones.z)] * aWeights.z + uBones[int(aBones.w)] * aWeights.w;
    vec3 normal = normalize(mat3(bone) * aNormal);
    vec4 body = bone * vec4(aPosition + aNormal * uInk, 1.0);
    vec4 eye = uView * body;
    gl_Position = uProjection * eye;
    vNormal = mat3(uView) * normal;
    vPosition = eye.xyz;
    vec4 light = uLight * vec4(eye.xyz + 0.004 * vNormal, 1.0);
    vShadow = light.xyz * 0.5 + 0.5;
    vRest = aRest;
    vMoved = aMoved;
    vSurface = vec2(aShade, aCloth);
}
