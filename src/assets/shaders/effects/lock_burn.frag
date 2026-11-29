#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_burn.frag.qsb lock_burn.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float time;
    float seed;
    vec4 peachColor;
    vec4 redColor;
    vec4 yellowColor;
    vec4 crustColor;
};

layout(binding = 1) uniform sampler2D source;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

vec2 hash22(vec2 p) {
    return vec2(
        fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123),
        fract(sin(dot(p, vec2(269.5, 183.3))) * 43758.5453123)
    );
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
        f.y
    );
}

float fbm(vec2 p) {
    float v = 0.0;
    v += 0.50 * noise(p);
    v += 0.28 * noise(p * 2.13 + vec2(17.3, 9.2));
    v += 0.14 * noise(p * 4.47 + vec2(31.7, 43.1));
    v += 0.08 * noise(p * 9.11 + vec2(11.9, 67.4));
    return v;
}

float evalMinDist(vec2 p, vec3 p0, vec3 p1, vec3 p2, vec3 p3) {
    float d0 = length(p - p0.xy) + p0.z;
    float d1 = length(p - p1.xy) + p1.z;
    float d2 = length(p - p2.xy) + p2.z;
    float d3 = length(p - p3.xy) + p3.z;
    return min(min(d0, d1), min(d2, d3));
}

void main() {
    vec2 uv = qt_TexCoord0;
    if (reveal <= 0.0) {
        fragColor = texture(source, uv) * qt_Opacity;
        return;
    }
    if (reveal >= 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    float aspect = itemSize.x / max(itemSize.y, 1.0);
    float px = 1.0 / max(itemSize.y, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y);

    float countPick = hash1(seed * 13.71 + 0.43);
    int numPts = countPick < 0.33 ? 2 : (countPick < 0.67 ? 3 : 4);

    vec3 pt0 = vec3(
        mix(0.18, 0.44, hash1(seed * 23.1 + 1.7)) * aspect,
        mix(0.22, 0.78, hash1(seed * 37.3 + 4.1)),
        0.0
    );

    vec3 pt1 = vec3(
        mix(0.56, 0.84, hash1(seed * 41.9 + 7.3)) * aspect,
        mix(0.20, 0.80, hash1(seed * 59.7 + 2.9)),
        0.03 + 0.05 * hash1(seed * 61.1 + 9.2)
    );

    vec3 pt2 = vec3(
        mix(0.25, 0.75, hash1(seed * 73.3 + 5.5)) * aspect,
        mix(0.16, 0.42, hash1(seed * 83.9 + 1.3)),
        numPts >= 3 ? (0.04 + 0.07 * hash1(seed * 89.3 + 6.7)) : 100.0
    );

    vec3 pt3 = vec3(
        mix(0.25, 0.75, hash1(seed * 97.1 + 8.4)) * aspect,
        mix(0.58, 0.84, hash1(seed * 107.3 + 3.6)),
        numPts >= 4 ? (0.06 + 0.08 * hash1(seed * 113.7 + 2.1)) : 100.0
    );

    float maxD = 0.001;
    maxD = max(maxD, evalMinDist(vec2(0.0, 0.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect, 0.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(0.0, 1.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect, 1.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect * 0.5, 0.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect * 0.5, 1.0), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(0.0, 0.5), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect, 0.5), pt0, pt1, pt2, pt3));
    maxD = max(maxD, evalMinDist(vec2(aspect * 0.5, 0.5), pt0, pt1, pt2, pt3));

    vec2 seedOff = vec2(hash1(seed * 19.1 + 3.3), hash1(seed * 29.7 + 8.1)) * 17.0;
    vec2 warp = vec2(
        fbm(p * 3.1 + seedOff),
        fbm(p * 3.1 + seedOff + vec2(13.7, 29.3))
    ) - 0.5;
    float detail = fbm(p * 6.4 + warp * 1.45 + seedOff * 0.5);
    float fine = noise(p * 24.0 + warp * 2.5 + seedOff);

    float minD = evalMinDist(p, pt0, pt1, pt2, pt3);
    float normDetail = clamp((detail - 0.18) / 0.64, 0.0, 1.0);
    float burnField = clamp(0.76 * (minD / maxD) + 0.24 * normDetail, 0.0, 1.0);

    float frontProg = clamp(reveal / 0.96, 0.0, 1.0);
    float front = mix(-0.02, 0.97, pow(frontProg, 0.95));

    float d = burnField - front + (fine - 0.5) * 0.016;
    float aa = max(2.2 * px, 0.0035);
    float paperMask = smoothstep(-aa, aa, d);

    float startFade = smoothstep(0.0, 0.045, reveal);
    float endFade = 1.0 - smoothstep(0.95, 1.0, reveal);

    vec4 accum = vec4(0.0);

    if (paperMask > 0.001) {
        vec2 heatUv = uv + (warp * 0.004) * (1.0 - smoothstep(0.0, 0.05, d)) * startFade;
        vec4 shot = texture(source, clamp(heatUv, 0.0, 1.0));

        float scorchOuter = (1.0 - smoothstep(0.0, 0.115, d)) * startFade;
        float scorchMid = (1.0 - smoothstep(0.0, 0.058, d)) * startFade;
        float charEdge = (1.0 - smoothstep(0.0, 0.025, d)) * startFade;

        vec3 toastCol = mix(crustColor.rgb * 0.48, vec3(0.22, 0.10, 0.03), 0.65);
        vec3 charCol = mix(crustColor.rgb * 0.18, vec3(0.04, 0.02, 0.015), 0.72);

        shot.rgb = mix(shot.rgb, shot.rgb * vec3(0.80, 0.58, 0.36), scorchOuter * 0.62);
        shot.rgb = mix(shot.rgb, toastCol * shot.a, scorchMid * 0.75);
        shot.rgb = mix(shot.rgb, charCol * shot.a, charEdge * 0.95);

        float charCrack = pow(max(0.0, noise(p * 34.0 + warp * 2.0 + seedOff)), 3.5);
        float coalGlow = charCrack * charEdge * (0.6 + 0.4 * sin(time * 14.0 + fine * 12.0));
        vec3 coalCol = mix(vec3(0.85, 0.18, 0.04), redColor.rgb, 0.45);
        shot.rgb = clamp(shot.rgb + coalCol * coalGlow * 0.85 * shot.a, 0.0, shot.a);

        accum = shot * paperMask;
    }

    float flickerNoise = noise(p * 16.0 - vec2(0.0, time * 4.5) + seedOff);
    float flicker = 0.68 + 0.32 * sin(time * 18.0 + flickerNoise * 10.0);
    float bandW = mix(0.014, 0.030, flickerNoise);

    float emberVis = startFade * endFade;
    float core = exp(-abs(d - 0.002) / max(bandW * 0.22, 0.002)) * (0.75 + 0.25 * flicker);
    float mid = exp(-abs(d - 0.005) / max(bandW * 0.58, 0.004)) * flicker;
    float outer = exp(-abs(d + 0.004) / max(bandW * 1.15, 0.008)) * (0.7 + 0.3 * flicker);

    vec3 coreCol = mix(vec3(1.0, 0.96, 0.80), yellowColor.rgb, 0.35);
    vec3 midCol = mix(vec3(1.0, 0.44, 0.08), peachColor.rgb, 0.48);
    vec3 outerCol = mix(vec3(0.68, 0.08, 0.03), redColor.rgb, 0.52);

    float rimA = clamp((outer * 0.65 + mid * 0.85 + core * 0.95) * emberVis, 0.0, 1.0);
    vec3 rimCol = outerCol * outer * 0.65 + midCol * mid * 0.95 + coreCol * core * 1.15;
    rimCol = clamp(rimCol / max(outer * 0.65 + mid * 0.95 + core * 1.15, 0.001), 0.0, 1.0);
    rimCol = mix(rimCol, coreCol, clamp(core * 0.85, 0.0, 1.0));

    vec4 emberPremul = vec4(rimCol * rimA, rimA);
    accum = emberPremul + accum * (1.0 - emberPremul.a);

    float fleckAlpha = 0.0;
    vec3 fleckRgb = vec3(0.0);
    float fleckGate = smoothstep(0.0, 0.05, reveal) * (1.0 - smoothstep(0.91, 0.99, reveal));

    if (fleckGate > 0.001) {
        float minDBelow = evalMinDist(p + vec2(0.0, 0.09), pt0, pt1, pt2, pt3);
        float fieldBelow = clamp(0.76 * (minDBelow / maxD) + 0.24 * normDetail, 0.0, 1.0);
        float spawnField = min(burnField, fieldBelow);

        for (int i = 0; i < 2; i++) {
            float fi = float(i);
            float sc = mix(18.0, 11.0, fi);
            float speed = mix(0.28, 0.46, fi);
            vec2 q = p * sc;
            q.y += time * speed * sc;
            q.x += sin(time * (2.4 + fi * 1.1) + p.y * 6.0 + seed * 11.0) * 0.48;
            vec2 cell = floor(q);
            vec2 f = fract(q) - 0.5;
            vec2 h = hash22(cell + vec2(fi * 31.7 + seed * 17.3, fi * 13.1 + seed * 29.9));
            float pick = hash21(cell + vec2(fi * 7.9 + seed * 43.1, 3.3));
            if (pick > 0.26) continue;

            vec2 offset = (h - 0.5) * 0.58;
            vec2 dp = f - offset;
            dp.x *= 1.35;
            float r = mix(0.065, 0.14, h.y) * mix(0.92, 1.25, fi);
            float shape = smoothstep(r, r * 0.18, length(dp));
            if (shape <= 0.001) continue;

            float age = front - spawnField;
            float lifeSpan = mix(0.22, 0.36, h.x);
            float life = clamp((age + 0.04) / lifeSpan, 0.0, 1.0);
            float alive = smoothstep(-0.02, 0.035, age + 0.04) * (1.0 - smoothstep(0.45, 1.0, life));

            float twinkle = 0.65 + 0.35 * sin(time * (14.0 + h.x * 10.0) + h.y * 40.0);
            float a = shape * alive * twinkle * fleckGate * mix(0.9, 1.0, fi);
            vec3 col = mix(mix(coreCol, midCol, smoothstep(0.0, 0.32, life)), outerCol, smoothstep(0.32, 0.85, life));
            if (a > fleckAlpha) {
                fleckAlpha = a;
                fleckRgb = col;
            }
        }
    }

    if (fleckAlpha > 0.001) {
        vec4 fleckPremul = vec4(fleckRgb * fleckAlpha, fleckAlpha);
        accum = fleckPremul + accum * (1.0 - fleckPremul.a);
    }

    fragColor = accum * qt_Opacity;
}
