#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o festive_snow.frag.qsb festive_snow.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float time;
    float u;
    float count;
    float emitMargin;
    float flakeAlpha;
    vec4 snowColor;
};

const float PI = 3.141592653589793;
const int MAX_PARTICLES = 64;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

float flakeDist(vec2 q, float c) {
    q = abs(q);
    vec2 n60 = vec2(-0.8660254037844386, 0.5);
    float d60 = dot(q, n60);
    if (d60 > 0.0) q -= 2.0 * d60 * n60;
    vec2 n30 = vec2(-0.5, 0.8660254037844386);
    float d30 = dot(q, n30);
    if (d30 > 0.0) q -= 2.0 * d30 * n30;
    float d = segDist(q, vec2(0.0), vec2(c - 0.5, 0.0));
    vec2 m = vec2(c * 0.58, 0.0);
    d = min(d, segDist(q, m, m + vec2(0.6967067093471654, 0.7173560908995228) * (c * 0.38)));
    return d;
}

vec4 over(vec4 dst, vec3 rgb, float a) {
    return vec4(rgb * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

vec4 drawFlake(vec4 dst, vec2 p, float lane, float sizeU, float dur, float rotDir, float phase, float idx) {
    float s = sizeU * u;
    float fall = fract(phase + time / dur);
    vec2 center = vec2(
        itemSize.x * lane + sin(fall * PI * 3.0 + idx * 1.6) * 10.0 * u,
        -s + (itemSize.y + s * 2.0) * fall + s * 0.5);
    vec2 rel = p - center;
    float c = s * 0.5;
    if (dot(rel, rel) > (c + s) * (c + s)) return dst;
    float th = -radians(fall * 240.0 * rotDir);
    vec2 q = vec2(rel.x * cos(th) - rel.y * sin(th), rel.x * sin(th) + rel.y * cos(th));
    float d = flakeDist(q, c);
    float w1 = max(1.6, s * 0.22) * 0.5;
    float w2 = max(0.8, s * 0.11) * 0.5;
    float a1 = clamp(w1 - d + 0.5, 0.0, 1.0) * 0.55 * flakeAlpha;
    float a2 = clamp(w2 - d + 0.5, 0.0, 1.0) * flakeAlpha;
    dst = over(dst, vec3(0.55, 0.65, 0.8), a1);
    dst = over(dst, vec3(0.984, 0.992, 1.0), a2);
    return dst;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec4 col = vec4(0.0);

    vec2 emitMin = vec2(emitMargin);
    vec2 emitSize = max(itemSize - 2.0 * emitMargin, vec2(0.0));
    int n = int(count);
    for (int i = 0; i < MAX_PARTICLES; i++) {
        if (i >= n) break;
        float fi = float(i);
        float life = 4.8 + 1.2 * (2.0 * hash(vec2(fi, 1.7)) - 1.0);
        float shifted = time + hash(vec2(fi, 9.1)) * life;
        float cycle = floor(shifted / life);
        float age = shifted - cycle * life;
        if (time - age < 0.0) continue;

        vec2 spawn = emitMin + emitSize * vec2(hash(vec2(fi, cycle + 3.3)), hash(vec2(fi, cycle + 7.9)));
        float ang = radians(90.0 + 16.0 * (2.0 * hash(vec2(fi, cycle + 11.2)) - 1.0));
        float mag = (12.0 + 4.0 * (2.0 * hash(vec2(fi, cycle + 13.6)) - 1.0)) * u;
        float wf = 1.0 + hash(vec2(fi, cycle + 17.4));
        float wp = hash(vec2(fi, cycle + 19.8)) * 2.0 * PI;
        float drift = 12.0 * u / wf * (cos(wp) - cos(wf * age + wp));
        vec2 pos = spawn + vec2(cos(ang), sin(ang)) * mag * age + vec2(drift, 0.0);

        float r = (3.0 + 1.1 * (2.0 * hash(vec2(fi, cycle + 23.1)) - 1.0)) * u * 0.5;
        vec2 dp = p - pos;
        float d2 = dot(dp, dp);
        if (d2 >= r * r) continue;
        float d = sqrt(d2);
        float t = age / life;
        float fade = min(t * 10.0, 1.0) * (1.0 - clamp((t - 0.75) * 4.0, 0.0, 1.0));
        float k = 1.0 - d / r;
        float a = k * k * (3.0 - 2.0 * k) * snowColor.a * 0.28 * fade;
        col = over(col, snowColor.rgb, a);
    }

    if (flakeAlpha > 0.0) {
        col = drawFlake(col, p, 0.16, 9.0, 15.2, 1.0, 0.18, 0.0);
        col = drawFlake(col, p, 0.54, 8.2, 17.0, -1.0, 0.61, 1.0);
        col = drawFlake(col, p, 0.86, 9.6, 14.4, 1.0, 0.37, 2.0);
    }

    fragColor = col * qt_Opacity;
}
