#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_blizzard.frag.qsb lock_blizzard.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float time;
    vec4 snowColor;
    vec4 shadeColor;
    vec4 frostColor;
    vec4 red;
    vec4 green;
    vec4 gold;
};

layout(binding = 1) uniform sampler2D source;

const float BURY = 0.5;
const float FEATHER = 0.05;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
    return vec2(hash(p), hash(p + 17.31));
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
    return 0.52 * noise(p) + 0.30 * noise(p * 2.7 + 19.1) + 0.18 * noise(p * 7.3 + 47.3);
}

float fbm2(vec2 p) {
    return 0.63 * noise(p) + 0.37 * noise(p * 2.7 + 19.1);
}

float sweep(float field, float t) {
    float k = t * (1.0 + 2.0 * FEATHER) - FEATHER;
    return 1.0 - smoothstep(k - FEATHER, k + FEATHER, field);
}

float rim(float field, float t) {
    float k = t * (1.0 + 2.0 * FEATHER) - FEATHER;
    return exp(-abs(field - k) / (FEATHER * 0.6)) * sin(3.14159265 * t);
}

float flakes(vec2 uv, float density) {
    float a = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float scale = mix(16.0, 5.0, fi * 0.5);
        float speed = mix(0.45, 1.1, fi * 0.5);
        vec2 q = uv * scale;
        q.y -= time * speed * scale;
        q.x += time * speed * scale * 0.45;
        vec2 cell = floor(q);
        vec2 f = fract(q) - 0.5;
        vec2 h = hash2(cell + fi * 31.7);
        if (hash(cell + fi * 7.9 + 3.3) > density) continue;
        vec2 o = (h - 0.5) * 0.6;
        o.x += sin(time * (1.3 + h.y) + h.x * 6.28) * 0.12;
        vec2 d = f - o;
        d.y *= 0.75;
        float r = mix(0.05, 0.11, h.y) * mix(0.8, 1.25, fi * 0.5);
        float flake = smoothstep(r, r * 0.35, length(d));
        a = max(a, flake * mix(0.55, 1.0, fi * 0.5));
    }
    return a;
}

void main() {
    vec2 q = qt_TexCoord0;
    vec2 p = q * itemSize;
    vec2 uv = p / max(itemSize.y, 1.0);
    float halfH = max(itemSize.y * 0.5, 1.0);

    float edge = min(min(p.x, itemSize.x - p.x), min(p.y, itemSize.y - p.y)) / halfH;
    float drift = (1.0 - q.y) * 1.6;
    float base = clamp(min(edge, drift), 0.0, 1.0);
    vec2 warp = vec2(fbm2(uv * 2.4 + 3.1), fbm2(uv * 2.4 + 11.7)) - 0.5;

    float bury = clamp(reveal / BURY, 0.0, 1.0);
    bury = bury * bury;
    float melt = clamp((reveal - BURY) / (1.0 - BURY), 0.0, 1.0);
    melt = 1.0 - (1.0 - melt) * (1.0 - melt);
    bool buried = reveal >= BURY;

    float cover;
    float rimA;
    if (buried) {
        float meltField = clamp(((1.0 - base) * 0.6 + fbm(uv * 3.3 + warp * 2.0 + 29.0) * 0.4 - 0.08) / 0.84, 0.0, 1.0);
        cover = 1.0 - sweep(meltField, melt);
        rimA = rim(meltField, melt) * 0.7;
    } else {
        float frostField = clamp((base * 0.68 + fbm(uv * 5.5 + warp * 1.6) * 0.32 - 0.06) / 0.86, 0.0, 1.0);
        cover = sweep(frostField, bury);
        rimA = rim(frostField, bury) * 0.55 * (1.0 - cover);
    }

    vec4 accum = vec4(0.0);
    if (!buried) {
        vec4 shot = texture(source, q);
        shot.rgb = mix(shot.rgb, frostColor.rgb * shot.a, 0.22 * bury);
        accum = shot;
    }

    if (cover > 0.0) {
        float tone = 0.55 + 0.45 * fbm(uv * 9.0 + 5.0);
        vec3 snow = mix(shadeColor.rgb, snowColor.rgb, tone);
        float glintSize = max(itemSize.y / 70.0, 3.0);
        vec2 glintCell = floor(p / glintSize);
        float glintSeed = hash(glintCell + 41.3);
        if (glintSeed > 0.985) {
            vec2 gp = fract(p / glintSize) - 0.5 - (hash2(glintCell + 9.1) - 0.5) * 0.4;
            float star = max(smoothstep(0.22, 0.0, length(gp)), smoothstep(0.05, 0.0, min(abs(gp.x), abs(gp.y))) * smoothstep(0.45, 0.0, length(gp)));
            float twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(time * 7.0 + glintSeed * 600.0));
            float pick = fract(glintSeed * 977.0);
            vec3 tint = pick < 0.33 ? red.rgb : (pick < 0.66 ? green.rgb : gold.rgb);
            snow = mix(snow, tint, star * twinkle * 0.9);
        }
        accum = vec4(snow, 1.0) * cover + accum * (1.0 - cover);
    }
    accum = vec4(frostColor.rgb, 1.0) * rimA + accum * (1.0 - rimA);

    float storm = smoothstep(0.0, 0.25, reveal) * (1.0 - smoothstep(0.8, 1.0, reveal));
    float fa = flakes(uv, 0.18 + 0.5 * storm) * min(1.0, storm * 3.0);
    vec3 flakeColor = mix(snowColor.rgb, shadeColor.rgb, cover * 0.6);
    accum = vec4(flakeColor, 1.0) * fa + accum * (1.0 - fa);

    fragColor = accum * qt_Opacity;
}
