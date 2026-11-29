#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_flip.frag.qsb lock_flip.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float seed;
    vec4 rimColor;
    vec4 accentColor;
    vec4 shadowColor;
};

layout(binding = 1) uniform sampler2D source;

const float PI = 3.141592653589793;
const float ROWS = 10.0;
const float PERSP = 0.13;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec2 uv = qt_TexCoord0;
    if (reveal <= 0.0) {
        fragColor = texture(source, uv) * qt_Opacity;
        return;
    }
    if (reveal >= 0.98) {
        fragColor = vec4(0.0);
        return;
    }

    float aspect = itemSize.x / max(itemSize.y, 1.0);
    float px = 1.0 / max(itemSize.y, 1.0);
    vec2 pos = vec2(uv.x * aspect, uv.y);

    float cols = max(1.0, floor(ROWS * aspect + 0.5));
    vec2 cellSize = vec2(aspect / cols, 1.0 / ROWS);
    vec2 halfCell = 0.5 * cellSize;

    float cornerPick = floor(hash1(seed * 19.37 + 2.1) * 4.0);
    vec2 origin = vec2(
        (cornerPick == 1.0 || cornerPick == 3.0) ? 1.0 : 0.0,
        cornerPick >= 2.0 ? 1.0 : 0.0
    );
    float flipDir = origin.x > 0.5 ? -1.0 : 1.0;

    vec2 baseCell = clamp(floor(pos / cellSize), vec2(0.0), vec2(cols - 1.0, ROWS - 1.0));
    float aa = max(1.5 * px, 0.0012);
    float endFade = 1.0 - smoothstep(0.93, 0.975, reveal);

    bool frontHit = false;
    float bestFrontZ = -1e5;
    vec4 bestFrontCol = vec4(0.0);

    float bgShadow = 0.0;
    float bgShadowZ = -1e5;
    vec4 backRimAccum = vec4(0.0);
    float backRimZ = -1e5;

    for (int ny = -1; ny <= 1; ny++) {
        for (int nx = -1; nx <= 1; nx++) {
            vec2 cell = baseCell + vec2(float(nx), float(ny));
            if (cell.x < 0.0 || cell.x >= cols || cell.y < 0.0 || cell.y >= ROWS) continue;

            vec2 center = (cell + 0.5) * cellSize;
            vec2 nc = (cell + 0.5) / vec2(cols, ROWS);
            vec2 dOrig = abs(nc - origin);
            float diag = 0.5 * (dOrig.x + dOrig.y);

            float jitter = (hash21(cell + vec2(seed * 37.3 + 5.1, seed * 61.7 + 9.3)) - 0.5) * 0.13;
            float tStart = clamp(diag * 0.65 + 0.01 + jitter * 0.58, 0.0, 0.67);
            float flipDur = 0.29;
            float u = clamp((reveal - tStart) / flipDur, 0.0, 1.0);

            if (u >= 1.0) continue;

            float easeU = u * u * (3.0 - 2.0 * u);
            float angle = easeU * PI;
            float c = cos(angle);
            float s = sin(angle);
            float lift = s;
            float scale = 1.0 + 0.055 * lift;
            float hw = halfCell.x * scale;
            float hh = halfCell.y * scale;
            float k = PERSP * s * flipDir;

            float cSign = c >= 0.0 ? 1.0 : -1.0;
            float cEff = cSign * max(abs(c), 0.016);
            float cardZ = lift * 0.6 + (c >= 0.0 ? 0.05 : 0.02);

            if (u > 0.002 && u < 0.58) {
                vec2 shOff = vec2(0.015 * flipDir, 0.020) * lift;
                vec2 sdx = (pos - shOff) - center;
                float sDenom = hw * cEff + k * sdx.x;
                if (sDenom * cSign > 1e-5) {
                    float slx = sdx.x / sDenom;
                    float sw = 1.0 - k * slx;
                    if (sw > 0.35) {
                        float sly = (sdx.y * sw) / hh;
                        vec2 sEdge = (1.0 - abs(vec2(slx, sly))) * vec2(hw * max(abs(cEff), 0.12), hh) / sw;
                        float sMin = min(sEdge.x, sEdge.y);
                        float blurW = 0.016 * lift + px;
                        float shMask = smoothstep(-blurW, blurW * 0.5, sMin);
                        float shFade = (1.0 - smoothstep(0.40, 0.58, u)) * lift;
                        float shStrength = shMask * shFade * 0.48;
                        if (shStrength > bgShadow) {
                            bgShadow = shStrength;
                            bgShadowZ = cardZ;
                        }
                    }
                }
            }

            vec2 d = pos - center;
            float denom = hw * cEff + k * d.x;
            if (denom * cSign <= 1e-5) continue;

            float lx = d.x / denom;
            float wPersp = 1.0 - k * lx;
            if (wPersp <= 0.35) continue;

            float ly = (d.y * wPersp) / hh;
            if (abs(lx) > 1.04 || abs(ly) > 1.04) continue;

            float screenX = (1.0 - abs(lx)) * hw * max(abs(cEff), 0.06) / wPersp;
            float screenY = (1.0 - abs(ly)) * hh / wPersp;
            float minEdge = min(screenX, screenY);

            if (minEdge < -aa) continue;

            float depth = cardZ + 0.08 * (1.0 - wPersp);

            if (c >= 0.0) {
                float mask = u <= 0.001 ? 1.0 : smoothstep(-aa, aa, minEdge);
                if (mask > 0.001 && (!frontHit || depth > bestFrontZ)) {
                    vec2 origPos = center + vec2(clamp(lx, -1.0, 1.0), clamp(ly, -1.0, 1.0)) * halfCell;
                    vec2 origUV = clamp(vec2(origPos.x / aspect, origPos.y), 0.0, 1.0);
                    vec4 shot = texture(source, origUV);

                    float facing = clamp(abs(c), 0.0, 1.0);
                    float shade = mix(0.40, 1.0, pow(facing, 0.55));
                    float sheen = pow(lift, 1.5) * exp(-pow((lx - 0.22 * flipDir) * 2.0, 2.0)) * 0.24;
                    shot.rgb = shot.rgb * shade + mix(rimColor.rgb, vec3(1.0), 0.45) * sheen * shot.a;

                    float bevelW = max(1.8 * px, 0.0024);
                    float bevel = (1.0 - smoothstep(0.0, bevelW, minEdge)) * smoothstep(0.05, 0.35, lift);
                    vec3 bevelCol = mix(rimColor.rgb, accentColor.rgb, 0.30);
                    shot.rgb = mix(shot.rgb, bevelCol * shot.a, bevel * (0.25 + 0.55 * lift));

                    frontHit = true;
                    bestFrontZ = depth;
                    bestFrontCol = shot * (mask * endFade);
                }
            } else {
                float backT = clamp((angle - 0.5 * PI) / (0.5 * PI), 0.0, 1.0);
                float backFade = (1.0 - smoothstep(0.20, 0.78, backT)) * endFade;
                if (backFade > 0.001) {
                    float rimW = max(1.7 * px, 0.0022);
                    float rimLine = (1.0 - smoothstep(0.0, rimW, minEdge)) * smoothstep(-aa, aa, minEdge);
                    float rimGlow = exp(-max(minEdge, 0.0) / max(rimW * 2.0, 0.004)) * smoothstep(-aa, aa, minEdge) * 0.18;
                    float rimA = clamp((rimLine * 0.85 + rimGlow) * backFade * (0.35 + 0.65 * lift), 0.0, 0.85);
                    if (rimA > 0.001 && depth >= backRimZ) {
                        vec3 rimCol = mix(rimColor.rgb, accentColor.rgb, 0.38);
                        backRimAccum = vec4(rimCol * rimA, rimA);
                        backRimZ = depth;
                    }
                }
            }
        }
    }

    vec4 accum = vec4(0.0);
    float bgShA = bgShadow * endFade;
    if (bgShA > 0.001) {
        accum = vec4(shadowColor.rgb * bgShA, bgShA);
    }

    if (frontHit) {
        vec4 fCol = bestFrontCol;
        if (bgShadow > 0.001 && bgShadowZ > bestFrontZ + 0.04) {
            fCol.rgb = mix(fCol.rgb, shadowColor.rgb * fCol.a, bgShadow * 0.62);
        }
        accum = fCol + accum * (1.0 - fCol.a);
    }

    if (backRimAccum.a > 0.001 && (!frontHit || backRimZ > bestFrontZ)) {
        accum = backRimAccum + accum * (1.0 - backRimAccum.a);
    }

    fragColor = accum * qt_Opacity;
}
