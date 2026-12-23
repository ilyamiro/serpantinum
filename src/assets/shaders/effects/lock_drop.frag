#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_drop.frag.qsb lock_drop.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float time;
    float seed;
    vec4 rimColor;
    vec4 tintColor;
    vec4 shadowColor;
};

layout(binding = 1) uniform sampler2D source;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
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
    vec2 p = vec2(uv.x * aspect, uv.y);

    vec2 dropUV = vec2(
        mix(0.30, 0.70, hash1(seed * 17.31 + 1.13)),
        mix(0.30, 0.70, hash1(seed * 31.73 + 4.71))
    );
    vec2 center = vec2(dropUV.x * aspect, dropUV.y);

    float d00 = length(vec2(0.0, 0.0) - center);
    float d10 = length(vec2(aspect, 0.0) - center);
    float d01 = length(vec2(0.0, 1.0) - center);
    float d11 = length(vec2(aspect, 1.0) - center);
    float maxDist = max(max(d00, d10), max(d01, d11));

    vec2 dVec = p - center;
    float r = length(dVec);
    vec2 dir = r > 1e-4 ? dVec / r : vec2(1.0, 0.0);
    vec2 tang = vec2(-dir.y, dir.x);
    float ang = atan(dVec.y, dVec.x);

    float startFade = smoothstep(0.0, 0.04, reveal);
    float endFade = 1.0 - smoothstep(0.93, 0.975, reveal);

    float waveProg = clamp(reveal / 0.88, 0.0, 1.0);
    float waveR = pow(waveProg, 0.85) * (maxDist + 0.28);

    float clearProg = clamp((reveal - 0.10) / 0.86, 0.0, 1.0);
    float clearEase = mix(clearProg * clearProg * (3.0 - 2.0 * clearProg), pow(clearProg, 1.25), 0.35);
    float clearBaseR = clearEase * (maxDist + 0.12) - 0.025;

    float wobbleRaw = 0.018 * sin(ang * 3.0 + time * 3.1 + seed * 19.0)
                    + 0.013 * sin(ang * 5.0 - time * 4.4 + seed * 37.0)
                    + 0.008 * cos(ang * 8.0 + time * 5.6 + seed * 53.0);
    float wobbleDeriv = 0.018 * 3.0 * cos(ang * 3.0 + time * 3.1 + seed * 19.0)
                      + 0.013 * 5.0 * cos(ang * 5.0 - time * 4.4 + seed * 37.0)
                      - 0.008 * 8.0 * sin(ang * 8.0 + time * 5.6 + seed * 53.0);
    float wobbleEnv = smoothstep(0.02, 0.32, max(clearBaseR, 0.0)) * (1.0 - 0.35 * smoothstep(0.76, 1.0, clearProg));

    float clearR = clearBaseR + wobbleRaw * wobbleEnv;
    float s = r - clearR;

    float waveDist = r - waveR;
    float decay = exp(-r * 0.50);
    float frontEnv = exp(-pow(waveDist / 0.16, 2.0)) * startFade * (1.0 - 0.25 * waveProg);
    float behindFront = smoothstep(waveR + 0.06, waveR - 0.10, r) * startFade;

    float k1 = 36.0;
    float ph1 = r * k1 - time * 13.0 + wobbleRaw * 8.0;
    float slope1 = cos(ph1) * frontEnv * decay;

    float k2 = 54.0;
    float ph2 = r * k2 - time * 15.5 - wobbleRaw * 6.0 + seed * 9.0;
    float secEnv = behindFront * exp(-max(waveR - r, 0.0) * 1.45) * 0.50;
    float slope2 = cos(ph2) * secEnv * decay;

    float k3 = 74.0;
    float ph3 = max(s, 0.0) * k3 - time * 14.0 + ang * 2.0 + seed * 21.0;
    float capEnv = exp(-max(s, 0.0) * 9.0) * smoothstep(0.0, 0.10, clearProg);
    float slope3 = cos(ph3) * capEnv * 0.52;

    float totalSlope = slope1 * 1.15 + slope2 * 0.72 + slope3 * 0.65;
    float meniscusPull = -exp(-max(s, 0.0) * 26.0) * smoothstep(0.0, 0.08, clearProg) * 0.55;

    float softEdge = max(2.2 * px, mix(0.007, 0.015, smoothstep(0.0, 0.35, clearProg)));
    float screenMask = smoothstep(-softEdge, softEdge, s) * endFade;

    vec4 accum = vec4(0.0);

    if (screenMask > 0.001) {
        vec2 refractPos = dir * (totalSlope * 0.028 + meniscusPull * 0.022)
                        + tang * (wobbleDeriv * wobbleEnv * capEnv * 0.004);
        vec2 refractUV = vec2(refractPos.x / aspect, refractPos.y);
        vec2 baseUV = uv + refractUV;

        float fringeAmp = (frontEnv * 0.011 + capEnv * 0.007) * decay;
        vec2 fringeUV = vec2(dir.x / aspect, dir.y) * fringeAmp;

        vec4 sR = texture(source, clamp(baseUV + fringeUV, 0.0, 1.0));
        vec4 sG = texture(source, clamp(baseUV, 0.0, 1.0));
        vec4 sB = texture(source, clamp(baseUV - fringeUV, 0.0, 1.0));
        vec4 shot = vec4(sR.r, sG.g, sB.b, sG.a);

        vec3 n = normalize(vec3(-(dir * totalSlope * 1.65 + tang * wobbleDeriv * wobbleEnv * capEnv * 0.22), 1.0));
        vec3 lightDir = normalize(vec3(-0.48, -0.68, 0.55));
        vec3 halfVec = normalize(lightDir + vec3(0.0, 0.0, 1.0));
        float spec = pow(max(0.0, dot(n, halfVec)), 32.0);
        float crest = smoothstep(0.15, 0.95, totalSlope) * (frontEnv * 0.85 + secEnv * 0.55 + capEnv * 0.75);

        float troughShade = clamp(-totalSlope * 0.14, 0.0, 0.18);
        shot.rgb *= (1.0 - troughShade);

        float menDark = exp(-abs(s - 0.015) / 0.013) * smoothstep(0.0, 0.10, clearProg) * 0.24;
        shot.rgb = mix(shot.rgb, shadowColor.rgb * shot.a, menDark);

        vec3 hiCol = mix(rimColor.rgb, tintColor.rgb, 0.35);
        float specAmt = clamp(spec * 0.58 * (frontEnv + secEnv * 0.6 + capEnv * 0.8) + crest * 0.28, 0.0, 0.68);
        shot.rgb = clamp(shot.rgb + hiCol * specAmt * shot.a, 0.0, shot.a);

        accum = shot * screenMask;
    }

    float ringVis = smoothstep(0.0, 0.07, clearProg) * endFade;
    if (ringVis > 0.001) {
        float dirLight = 0.55 + 0.45 * clamp(dot(dir, normalize(vec2(-0.55, -0.83))) * 0.5 + 0.5, 0.0, 1.0);
        float menW = max(2.2 * px, 0.0065);
        float menCore = exp(-abs(s - 0.002) / menW) * ringVis;
        float menGlow = exp(-abs(s + 0.004) / (menW * 2.6)) * ringVis * 0.28;

        float innerTrail = exp(-abs(s + 0.026) / 0.011) * ringVis * 0.12 * (0.5 + 0.5 * sin(ang * 5.0 - time * 4.2 + seed * 13.0));

        vec3 menCol = mix(tintColor.rgb, rimColor.rgb, 0.55 * dirLight);
        float menA = clamp(menCore * 0.68 * dirLight + menGlow * 0.42 + innerTrail, 0.0, 0.80);
        vec4 menPremul = vec4(menCol * menA, menA);
        accum = menPremul + accum * (1.0 - menPremul.a);
    }

    float impactFlash = exp(-r * 15.0) * smoothstep(0.0, 0.025, reveal) * (1.0 - smoothstep(0.05, 0.18, reveal));
    if (impactFlash > 0.001) {
        float flA = impactFlash * 0.52;
        vec3 flCol = mix(tintColor.rgb, rimColor.rgb, 0.65);
        vec4 flPremul = vec4(flCol * flA, flA);
        accum = flPremul + accum * (1.0 - flPremul.a);
    }

    fragColor = accum * qt_Opacity;
}
