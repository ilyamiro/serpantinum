#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o festive_glow.frag.qsb festive_glow.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;
    float peakAlpha;
    float midAlpha;
    float midStop;
};

void main() {
    float d = length(qt_TexCoord0 * 2.0 - 1.0);
    float a = d < midStop
        ? mix(peakAlpha, midAlpha, d / midStop)
        : mix(midAlpha, 0.0, clamp((d - midStop) / (1.0 - midStop), 0.0, 1.0));
    a *= tint.a * qt_Opacity;
    fragColor = vec4(tint.rgb * a, a);
}
