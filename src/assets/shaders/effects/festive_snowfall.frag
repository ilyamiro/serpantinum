#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o festive_snowfall.frag.qsb festive_snowfall.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float time;
    float count;
    float swayAmp;
    float flakeOpacity;
    vec4 laneX;
    vec4 sizes;
    vec4 fallDur;
    vec4 delays;
    vec4 swayDur;
    vec4 rotDur;
};

const float PI = 3.141592653589793;

float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

float flakeDist(vec2 q, float c) {
    float d = 1e5;
    for (int i = 0; i < 6; i++) {
        float ang = float(i) * PI / 3.0;
        vec2 dir = vec2(cos(ang), sin(ang));
        d = min(d, segDist(q, vec2(0.0), dir * (c - 0.5)));
        vec2 m = dir * c * 0.58;
        d = min(d, segDist(q, m, m + vec2(cos(ang + 0.8), sin(ang + 0.8)) * c * 0.38));
        d = min(d, segDist(q, m, m + vec2(cos(ang - 0.8), sin(ang - 0.8)) * c * 0.38));
    }
    return d;
}

vec4 over(vec4 dst, vec3 rgb, float a) {
    return vec4(rgb * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec4 col = vec4(0.0);

    int n = int(count);
    for (int i = 0; i < 4; i++) {
        if (i >= n) break;
        float s = sizes[i];
        float fd = max(fallDur[i], 0.001);
        float cyc = mod(time, delays[i] + fd);
        if (cyc < delays[i]) continue;
        float f = (cyc - delays[i]) / fd;

        float sd = max(swayDur[i], 0.001);
        float sway = time < sd ? 0.5 - 0.5 * cos(PI * time / sd) : cos(PI * (time - sd) / sd);

        float c = s * 0.5;
        vec2 center = vec2(itemSize.x * laneX[i] + sway * swayAmp, -s + (itemSize.y + s) * f + c);
        vec2 rel = p - center;
        if (dot(rel, rel) > 2.0 * c * c) continue;

        float th = -radians(360.0 * time / max(rotDur[i], 0.001));
        vec2 q = vec2(rel.x * cos(th) - rel.y * sin(th), rel.x * sin(th) + rel.y * cos(th));
        if (max(abs(q.x), abs(q.y)) > c) continue;
        float d = flakeDist(q, c);
        float w1 = max(1.6, s * 0.22) * 0.5;
        float w2 = max(0.8, s * 0.11) * 0.5;
        vec4 fc = over(vec4(0.0), vec3(0.55, 0.65, 0.8), clamp(w1 - d + 0.5, 0.0, 1.0) * 0.55);
        fc = over(fc, vec3(0.984, 0.992, 1.0), clamp(w2 - d + 0.5, 0.0, 1.0));
        col = col * (1.0 - fc.a * flakeOpacity) + fc * flakeOpacity;
    }

    fragColor = col * qt_Opacity;
}
