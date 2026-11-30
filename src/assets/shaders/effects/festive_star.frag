#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o festive_star.frag.qsb festive_star.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float time;
    float starSize;
    float barWidth;
    vec4 rayColor;
    vec4 coreColor;
};

const float PI = 3.141592653589793;

float sdRoundBox(vec2 p, vec2 b, float r) {
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float ease(float x) {
    return 0.5 - 0.5 * cos(PI * x);
}

void main() {
    float tw = time < 1.2
        ? 0.65 + 0.35 * ease(time / 1.2)
        : 0.675 + 0.325 * cos(PI * (time - 1.2) / 1.2);

    float sc = 0.78 + 0.24 * tw;
    float th = -radians(20.0 * tw);
    vec2 rel = qt_TexCoord0 * itemSize - itemSize * 0.5;
    vec2 q = vec2(rel.x * cos(th) - rel.y * sin(th), rel.x * sin(th) + rel.y * cos(th)) / sc;

    float half_ = starSize * 0.5;
    float bw = barWidth * 0.5;
    float rays = min(sdRoundBox(q, vec2(half_, bw), bw), sdRoundBox(q, vec2(bw, half_), bw));
    float rayA = clamp(0.5 - rays * sc, 0.0, 1.0);
    float coreA = clamp(0.5 - (length(q) - starSize * 0.18) * sc, 0.0, 1.0);

    vec4 col = vec4(rayColor.rgb, 1.0) * rayA;
    col = vec4(coreColor.rgb, 1.0) * coreA + col * (1.0 - coreA);
    fragColor = col * (0.45 + 0.55 * tw) * qt_Opacity;
}
