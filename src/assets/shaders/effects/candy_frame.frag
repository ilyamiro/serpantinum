#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o candy_frame.frag.qsb candy_frame.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float radius;
    float borderWidth;
    float step;
    float phase;
    float innerLineWidth;
    float innerLineAlpha;
    vec4 stripeColor;
    vec4 creamColor;
};

float roundedBox(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 hs = itemSize * 0.5;
    float r = clamp(radius, 0.0, min(hs.x, hs.y));
    float shape = clamp(0.5 - roundedBox(p - hs, hs, r), 0.0, 1.0);
    if (shape <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float halfStep = step * 0.5;
    float f = mod(p.x + p.y - phase, step);
    float dd = f < halfStep ? min(f, halfStep - f) : -min(f - halfStep, step - f);
    float on = clamp(dd * 0.70710678 + 0.5, 0.0, 1.0);
    vec4 col = mix(creamColor, stripeColor, on);

    float a = shape * col.a;
    float lc = 0.0;
    if (borderWidth > 0.0) {
        float inner = roundedBox(p - hs, hs - vec2(borderWidth), max(0.0, r - borderWidth));
        a *= clamp(inner + 0.5, 0.0, 1.0);
        lc = clamp(innerLineWidth * 0.5 - abs(inner) + 0.5, 0.0, 1.0) * innerLineAlpha * shape;
    }

    fragColor = vec4(col.rgb * a * (1.0 - lc), a * (1.0 - lc) + lc) * qt_Opacity;
}
