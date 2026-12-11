#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o festive_bulbs.frag.qsb festive_bulbs.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 origin;
    float time;
    float u;
    float ub;
    float leftInset;
    float span;
    float swags;
    float hookY;
    float sag;
    float xScale;
    float count;
    float useFixed;
    float fixedTilt;
    float fixedPeriod;
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 d0;
    vec4 d1;
    vec4 d2;
    vec4 d3;
    vec4 l0;
    vec4 l1;
    vec4 l2;
    vec4 l3;
};

const float PI = 3.141592653589793;
const int MAX_BULBS = 48;
const vec3 CAP_FILL = vec3(0.541, 0.451, 0.275);
const vec3 CAP_EDGE = vec3(0.361, 0.290, 0.157);

float hash(float n) {
    return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

float sdRoundBox(vec2 p, vec2 b, float r) {
    r = min(r, min(b.x, b.y));
    vec2 q = abs(p) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cover(float d) {
    return clamp(0.5 - d, 0.0, 1.0);
}

vec4 over(vec4 dst, vec3 rgb, float a) {
    return vec4(rgb * a + dst.rgb * (1.0 - a), a + dst.a * (1.0 - a));
}

vec4 pick(int k, vec4 a, vec4 b, vec4 c, vec4 d) {
    int m = k - (k / 4) * 4;
    return m == 0 ? a : (m == 1 ? b : (m == 2 ? c : d));
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize - origin;
    vec4 col = vec4(0.0);

    float w = 5.0 * ub;
    float h = 8.0 * ub;
    float gh = h - 2.0 * ub;
    vec2 gc = vec2(w * 0.5, 2.0 * ub + gh * 0.5);
    float reach = 2.1 * w + h;
    float reach2 = reach * reach;
    float minAnchorY = hookY + min(0.75 * sag, sag) + 0.25 * u;
    float maxAnchorY = hookY + max(0.75 * sag, sag) + 0.25 * u;
    if (p.y < minAnchorY - reach || p.y > maxAnchorY + reach) {
        fragColor = vec4(0.0);
        return;
    }

    float swagSpan = span / max(swags, 1.0);
    int n = int(min(count, float(MAX_BULBS)));
    int kStart = 0;
    int kEnd = n;
    float stepX = swagSpan * xScale;
    if (stepX > 0.0001) {
        float baseX = leftInset * xScale;
        int iMin = int(floor(((p.x - reach) - baseX) / stepX - 0.75));
        int iMax = int(ceil(((p.x + reach) - baseX) / stepX - 0.25));
        kStart = iMin > 0 ? iMin * 3 : 0;
        kEnd = (iMax + 1) * 3 < n ? (iMax + 1) * 3 : n;
    }

    for (int off = 0; off < MAX_BULBS; off++) {
        int k = kStart + off;
        if (k >= kEnd) break;
        int i = k / 3;
        int j = k - i * 3;
        float t = 0.25 * float(j + 1);
        vec2 anchor = vec2(
            (leftInset + swagSpan * (float(i) + t)) * xScale,
            hookY + sag * 4.0 * t * (1.0 - t) + 0.25 * u);
        vec2 rel = p - anchor;
        if (dot(rel, rel) > reach2) continue;

        float tilt = -radians(useFixed > 0.5 ? fixedTilt : (hash(float(k) + 0.5) - 0.5) * 16.0);
        vec2 q = vec2(rel.x * cos(tilt) - rel.y * sin(tilt), rel.x * sin(tilt) + rel.y * cos(tilt)) + vec2(w * 0.5, 0.0);

        float period = useFixed > 0.5 ? fixedPeriod : 0.9 + 1.4 * hash(float(k) + 7.25);
        float glow = 0.625 + 0.375 * cos(PI * time / period);

        vec3 base = pick(k, c0, c1, c2, c3).rgb;
        vec3 dark = pick(k, d0, d1, d2, d3).rgb;
        vec3 light = pick(k, l0, l1, l2, l3).rgb;

        float dc = length(q - gc);
        col = over(col, base, cover(dc - 2.1 * w) * 0.12 * glow);
        col = over(col, base, cover(dc - 1.2 * w) * 0.3 * glow);

        float glass = cover(sdRoundBox(q - gc, vec2(w * 0.5, gh * 0.5), w * 0.5));
        col = over(col, dark, glass);
        col = over(col, light, glass * glow);

        vec2 hs = vec2(w * 0.3, gh * 0.32);
        vec2 hc = vec2(w * 0.22, 2.0 * ub + gh * 0.18) + hs * 0.5;
        col = over(col, vec3(1.0), cover(sdRoundBox(q - hc, hs * 0.5, hs.x * 0.5)) * (0.35 + 0.4 * glow));

        vec2 cs = vec2(w * 0.72, 2.6 * ub);
        vec2 cc = vec2(w * 0.5, cs.y * 0.5);
        float capD = sdRoundBox(q - cc, cs * 0.5, 0.8 * ub);
        float bw = max(0.5, 0.4 * ub);
        col = over(col, CAP_EDGE, cover(capD));
        col = over(col, CAP_FILL, cover(capD + bw));
    }

    fragColor = col * qt_Opacity;
}
