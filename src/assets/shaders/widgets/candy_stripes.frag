#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o candy_stripes.frag.qsb candy_stripes.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float radius;
    float fillRatio;
    float verticalFlag;
    float period;
    float phase;
    float unit;
    vec4 colorA;
    vec4 colorB;
};

float roundedBox(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    float w = itemSize.x;
    float h = itemSize.y;
    float v = clamp(fillRatio, 0.0, 1.0);
    if (v <= 0.001 || w <= 0.0 || h <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float r = min(radius, min(w, h) * 0.5);
    float shape = clamp(0.5 - roundedBox(p - itemSize * 0.5, itemSize * 0.5, r), 0.0, 1.0);

    bool vert = verticalFlag > 0.5;
    float fillEdge = vert ? (p.y - h * (1.0 - v)) : (w * v - p.x);
    float inFill = clamp(fillEdge + 0.5, 0.0, 1.0);

    float along = vert ? (p.y + p.x) : (p.x + p.y - h);
    float s = mod(along - phase, period);
    float halfBand = period * 0.21;
    float md = abs(s - halfBand);
    md = min(md, period - md);
    float stripe = clamp((halfBand - md) / 0.8 + 0.5, 0.0, 1.0);
    vec3 col = mix(colorB.rgb, colorA.rgb, stripe);

    float g = vert ? (p.x / w) : (p.y / h);
    vec3 shade = g < 0.5
        ? mix(col, vec3(1.0), mix(0.3, 0.04, g * 2.0))
        : mix(col, vec3(0.0), (g - 0.5) * 2.0 * 0.14);

    float lip = max(1.0, unit * 0.8);
    float lipA = (v < 0.995 && fillEdge >= 0.0 && fillEdge < lip) ? 0.2 : 0.0;
    shade = mix(shade, vec3(0.0), lipA);

    float a = shape * inFill;
    fragColor = vec4(shade * a, a) * qt_Opacity;
}
