#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_glitch.frag.qsb lock_glitch.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float time;
    float seed;
    vec4 mauveColor;
    vec4 tealColor;
    vec4 textColor;
    vec4 crustColor;
};

layout(binding = 1) uniform sampler2D source;

const float TAU = 6.283185307179586;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float luma(vec3 c) {
    return dot(c, vec3(0.299, 0.587, 0.114));
}

float sampleLuma(vec2 u) {
    return luma(texture(source, clamp(u, 0.0, 1.0)).rgb);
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

    float px = 1.0 / max(itemSize.y, 1.0);
    float startFade = smoothstep(0.0, 0.03, reveal);
    float endFade = 1.0 - smoothstep(0.93, 0.975, reveal);

    float glitchEnv = smoothstep(0.0, 0.06, reveal) * (1.0 - smoothstep(0.62, 0.94, reveal));
    float tStep = floor(reveal * 28.0);
    float tStepSlow = floor(reveal * 12.0);
    float burst = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(reveal * 30.0 + seed * 17.3), 2.0);

    float yWarp1 = uv.y + 0.040 * sin(uv.y * 15.0 + seed * 13.7) + 0.022 * cos(uv.y * 29.0 + tStepSlow * 4.1);
    float slice1 = floor(yWarp1 * 13.0);
    float h1 = hash21(vec2(slice1, tStep + seed * 47.3));
    float jump1 = step(0.64, h1) * (hash21(vec2(slice1 + 19.3, tStep + seed * 11.1)) - 0.5) * 0.18;

    float yWarp2 = uv.y + 0.015 * sin(uv.y * 39.0 - tStep * 2.9 + seed * 29.1);
    float slice2 = floor(yWarp2 * 36.0);
    float h2 = hash21(vec2(slice2, tStep * 1.7 + seed * 73.1));
    float jump2 = step(0.74, h2) * (hash21(vec2(slice2 + 7.7, tStep + seed * 31.7)) - 0.5) * 0.09;

    float rawSliceShift = (jump1 + jump2) * glitchEnv * burst;

    vec2 blockGrid = vec2(12.0, 22.0);
    vec2 blockCell = floor(uv * blockGrid);
    float blkHash = hash21(blockCell + vec2(tStepSlow * 9.3, seed * 41.9));
    bool isQuantBlock = blkHash > 0.92 && glitchEnv > 0.10;
    float blkShift = isQuantBlock ? (hash21(blockCell + vec2(3.7, tStep)) - 0.5) * 0.08 * glitchEnv : 0.0;

    float colCount = 136.0;
    float subCount = 272.0;
    float colId = floor(uv.x * colCount);
    float subId = floor(uv.x * subCount);
    float colX = (colId + 0.5) / colCount;

    float colBright = (sampleLuma(vec2(colX, 0.18)) + sampleLuma(vec2(colX, 0.50)) + sampleLuma(vec2(colX, 0.82))) / 3.0;
    float colRand = hash1(colId * 31.3 + seed * 17.9);
    float subRand = hash1(subId * 19.7 + seed * 53.1);
    float brightFactor = clamp(colBright * 0.65 + colRand * 0.25 + subRand * 0.10, 0.0, 1.0);

    float dripStart = mix(0.36, 0.10, brightFactor);
    float dripDur = mix(0.58, 0.44, brightFactor);
    float colProg = clamp((reveal - dripStart) / dripDur, 0.0, 1.0);
    float dropY = pow(colProg, 1.65) * 1.12;

    float meltCalm = 1.0 - smoothstep(0.04, 0.30, colProg);
    float sliceShift = rawSliceShift * (0.15 + 0.85 * meltCalm);

    float scanCount = clamp(itemSize.y * 0.30, 36.0, 180.0);
    float scanWave = 0.5 + 0.5 * sin(uv.y * scanCount * TAU);
    float scanAlt = step(0.5, fract(uv.y * scanCount * 0.5));
    vec3 scanTint = mix(mauveColor.rgb, tealColor.rgb, scanAlt);

    vec4 accum = vec4(0.0);

    if (uv.y >= dropY) {
        vec2 sampleUV = uv;
        sampleUV.x += sliceShift + blkShift * meltCalm;
        if (isQuantBlock && meltCalm > 0.25) {
            vec2 qGrid = vec2(60.0, 38.0);
            sampleUV = (floor(sampleUV * qGrid) + 0.5) / qGrid;
        }

        float rgbSplit = min(0.028, (0.003 + 0.011 * burst + abs(sliceShift) * 0.16 + colProg * 0.005) * max(glitchEnv, colProg * 0.40) * startFade);

        float meltSlide = dropY * 0.54;
        float baseY = max(0.0, sampleUV.y - meltSlide);

        vec4 baseR = texture(source, clamp(vec2(sampleUV.x + rgbSplit, baseY), 0.0, 1.0));
        vec4 baseG = texture(source, clamp(vec2(sampleUV.x, baseY), 0.0, 1.0));
        vec4 baseB = texture(source, clamp(vec2(sampleUV.x - rgbSplit, baseY), 0.0, 1.0));
        vec4 shot = vec4(baseR.r, baseG.g, baseB.b, baseG.a);

        if (colProg > 0.01) {
            float streakBlend = smoothstep(0.01, 0.22, colProg);
            float streakSpan = min(dropY * 0.55, 0.30) * (0.65 + 0.70 * brightFactor);
            vec3 bestCol = shot.rgb;
            float bestL = luma(bestCol);

            for (int i = 1; i <= 4; i++) {
                float fi = float(i) * 0.25;
                float ty = clamp(baseY - streakSpan * fi, 0.0, 1.0);
                vec3 tap = texture(source, clamp(vec2(sampleUV.x, ty), 0.0, 1.0)).rgb;
                float tl = luma(tap);
                if (tl > bestL) {
                    bestL = tl;
                    bestCol = tap;
                }
            }

            float distFromTop = uv.y - dropY;
            float topStreak = 0.50 + 0.50 * exp(-distFromTop * 4.0);
            shot.rgb = mix(shot.rgb, bestCol, streakBlend * topStreak * 0.88);
        }

        if (isQuantBlock && meltCalm > 0.25) {
            shot.rgb = floor(shot.rgb * 5.0 + 0.5) / 5.0;
            vec3 qTint = hash21(blockCell + vec2(seed * 13.1, 2.7)) > 0.5 ? mauveColor.rgb : tealColor.rgb;
            shot.rgb = mix(shot.rgb, qTint * shot.a, 0.16 * glitchEnv * meltCalm);
        }

        float scanAmt = (0.05 + 0.08 * scanWave) * glitchEnv;
        shot.rgb = mix(shot.rgb, scanTint * shot.a, scanAmt * 0.40);
        shot.rgb *= (1.0 - 0.09 * (1.0 - scanWave) * glitchEnv);

        float edgeDist = uv.y - dropY;
        float dripRim = exp(-edgeDist / max(3.0 * px, 0.007)) * smoothstep(0.0, 0.06, colProg);
        vec3 rimTint = mix(tealColor.rgb, mauveColor.rgb, colRand);
        shot.rgb = mix(shot.rgb, mix(rimTint, textColor.rgb, 0.35) * shot.a, dripRim * 0.58);

        accum = shot * endFade;
    } else {
        float clearedAge = dropY - uv.y;
        float ghostFade = smoothstep(0.36, 0.0, clearedAge) * endFade;
        if (ghostFade > 0.01) {
            float gStep = floor(reveal * 24.0);
            vec2 gCell = floor(vec2(uv.x * 10.0, uv.y * 30.0));
            float gPick = hash21(gCell + vec2(gStep * 13.7, seed * 89.3));
            float thresh = mix(0.955, 0.988, smoothstep(0.60, 0.95, reveal));
            if (gPick > thresh) {
                float offX = (hash21(gCell + vec2(5.1, gStep * 3.3)) - 0.5) * 0.12;
                vec4 gShot = texture(source, clamp(vec2(uv.x + offX, uv.y), 0.0, 1.0));
                vec3 gTint = hash21(gCell + vec2(seed * 23.1, 11.7)) > 0.5 ? mauveColor.rgb : tealColor.rgb;
                float gMode = hash21(gCell + vec2(gStep * 5.9, seed * 7.1));
                vec3 col = gMode > 0.38 ? mix(gShot.rgb, gTint, 0.32) : mix(gTint, textColor.rgb, 0.20);
                float a = clamp(ghostFade * mix(0.40, 0.72, fract(gPick * 47.0)), 0.0, 0.74);
                accum = vec4(col * a, a);
            } else {
                vec2 sCell = floor(vec2(uv.x * 6.0, uv.y * 58.0));
                float sPick = hash21(sCell + vec2(gStep * 17.1, seed * 37.9));
                if (sPick > mix(0.972, 0.994, smoothstep(0.65, 0.95, reveal))) {
                    vec3 sCol = hash21(sCell + vec2(seed * 41.3, 1.9)) > 0.5 ? tealColor.rgb : mauveColor.rgb;
                    float sa = ghostFade * 0.48;
                    accum = vec4(sCol * sa, sa);
                }
            }
        }
    }

    fragColor = accum * qt_Opacity;
}
