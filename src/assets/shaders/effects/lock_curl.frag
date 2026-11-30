#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_curl.frag.qsb lock_curl.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float seed;
    vec4 backColor;
    vec4 shadowColor;
    vec4 highlightColor;
};

layout(binding = 1) uniform sampler2D source;

const float PI = 3.141592653589793;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float sdRect(vec2 p, vec2 size) {
    vec2 d = max(-p, p - size);
    return max(d.x, d.y);
}

vec4 makeBackColor(vec2 uv, float light, float spec) {
    vec4 src = texture(source, clamp(uv, 0.0, 1.0));
    float luma = dot(src.rgb, vec3(0.299, 0.587, 0.114));
    vec3 desat = mix(vec3(luma), src.rgb, 0.22);
    vec3 baseCol = mix(desat * 0.55, backColor.rgb, 0.34);
    vec3 lit = baseCol * light + highlightColor.rgb * spec;
    return vec4(clamp(lit, 0.0, 1.0), 1.0);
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
    vec2 rectSize = vec2(aspect, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y);

    float cornerPick = floor(hash1(seed * 19.37 + 2.1) * 4.0);
    vec2 startCorner = vec2(aspect, 1.0);
    if (cornerPick < 1.0) {
        startCorner = vec2(aspect, 1.0);
    } else if (cornerPick < 2.0) {
        startCorner = vec2(aspect, 0.0);
    } else if (cornerPick < 3.0) {
        startCorner = vec2(0.0, 1.0);
    } else {
        startCorner = vec2(0.0, 0.0);
    }
    vec2 oppCorner = rectSize - startCorner;

    vec2 baseDir = normalize(oppCorner - startCorner);
    float angJitter = (hash1(seed * 41.13 + 7.9) - 0.5) * 0.22;
    float ca = cos(angJitter);
    float sa = sin(angJitter);
    vec2 dir = vec2(ca * baseDir.x - sa * baseDir.y, sa * baseDir.x + ca * baseDir.y);

    float p00 = dot(vec2(0.0, 0.0), dir);
    float p10 = dot(vec2(aspect, 0.0), dir);
    float p01 = dot(vec2(0.0, 1.0), dir);
    float p11 = dot(vec2(aspect, 1.0), dir);
    float minProj = min(min(p00, p10), min(p01, p11));
    float maxProj = max(max(p00, p10), max(p01, p11));

    float prog = mix(reveal, reveal * reveal * (3.0 - 2.0 * reveal), 0.35);
    float R = mix(0.032, 0.21, smoothstep(0.0, 0.85, reveal));
    float endR = 0.21;
    float shadowSpan = 0.14;
    float cylPos = mix(minProj - 0.002, maxProj + endR + shadowSpan, prog);

    float s = dot(p, dir) - cylPos;
    float startFade = smoothstep(0.0, 0.04, reveal);
    float endFade = 1.0 - smoothstep(0.95, 1.0, reveal);

    vec3 lightDir = normalize(vec3(-dir.x * 0.38, -dir.y * 0.38, 0.92));
    vec3 halfVec = normalize(lightDir + vec3(0.0, 0.0, 1.0));
    float aa = max(1.5 * px, 0.0012);

    vec4 accum = vec4(0.0);

    if (s >= 0.0) {
        vec4 front = texture(source, uv);

        vec2 pBack = p - (2.0 * s + PI * R) * dir;
        float sdBack = sdRect(pBack, rectSize);
        float backMask = smoothstep(aa, -aa, sdBack);

        vec2 pBackShadow = pBack - dir * (0.28 * R);
        float sdBackSh = sdRect(pBackShadow, rectSize);
        float flapShadow = smoothstep(0.18 * R + 0.035, -0.02, sdBackSh) * 0.36;
        float creaseShadow = exp(-s / max(R * 0.55, 0.015)) * 0.32 * smoothstep(0.08, -0.04, sdBack);
        float frontShade = 1.0 - clamp(max(flapShadow, creaseShadow), 0.0, 0.52) * startFade;
        front.rgb *= frontShade;

        accum = front;

        if (backMask > 0.001) {
            float creaseAO = 0.78 + 0.22 * smoothstep(0.0, R * 0.85, s);
            vec4 backCol = makeBackColor(pBack / rectSize, 0.92 * creaseAO, 0.04 * (1.0 - smoothstep(0.0, R * 0.5, s)));
            float edgeHighlight = (1.0 - smoothstep(0.0, max(2.2 * px, 0.003), -sdBack)) * 0.16;
            backCol.rgb = clamp(backCol.rgb + highlightColor.rgb * edgeHighlight, 0.0, 1.0);
            accum = mix(accum, backCol, backMask);
        }
    } else {
        float wpShadow = 0.0;
        float distPastRoll = max(0.0, -R - s);
        float shWidth = mix(0.07, 0.16, smoothstep(0.0, 0.6, reveal));
        vec2 pRollRef = p - (s + 0.5 * PI * R) * dir;
        float sdRollRef = sdRect(pRollRef, rectSize);
        float rollSpanMask = smoothstep(shWidth, -0.02, sdRollRef);
        if (s >= -R) {
            float underSh = smoothstep(-R, 0.0, s);
            wpShadow = 0.50 * (0.55 + 0.45 * underSh) * rollSpanMask;
        } else {
            wpShadow = 0.46 * exp(-distPastRoll / max(shWidth * 0.44, 0.01)) * rollSpanMask;
        }
        float wpShA = wpShadow * startFade * endFade;
        if (wpShA > 0.001) {
            accum = vec4(shadowColor.rgb * wpShA, wpShA);
        }

        if (s >= -R - aa) {
            float uCyl = clamp(-s / R, 0.0, 1.0);
            float theta = asin(uCyl);
            float sinT = uCyl;
            float cosT = sqrt(max(0.0, 1.0 - uCyl * uCyl));
            float cylEdgeAA = smoothstep(-R - aa, -R + aa, s);

            float alphaBot = theta;
            vec2 pBot = p - (s + alphaBot * R) * dir;
            float sdBot = sdRect(pBot, rectSize);
            float botMask = smoothstep(aa, -aa, sdBot) * cylEdgeAA;

            if (botMask > 0.001) {
                vec3 nBot = normalize(vec3(dir * sinT, cosT));
                float lambert = 0.32 + 0.68 * max(0.0, dot(nBot, lightDir));
                float spec = pow(max(0.0, dot(nBot, halfVec)), 16.0) * 0.14;
                vec4 botCol = texture(source, clamp(pBot / rectSize, 0.0, 1.0));
                botCol.rgb = clamp(botCol.rgb * lambert + highlightColor.rgb * spec * botCol.a, 0.0, botCol.a);
                botCol *= botMask;
                accum = botCol + accum * (1.0 - botCol.a);
            }

            float alphaTop = PI - theta;
            vec2 pTop = p - (s + alphaTop * R) * dir;
            float sdTop = sdRect(pTop, rectSize);
            float topMask = smoothstep(aa, -aa, sdTop) * cylEdgeAA;

            if (topMask > 0.001) {
                vec3 nTop = normalize(vec3(-dir * sinT, cosT));
                float lambert = 0.36 + 0.68 * max(0.0, dot(nTop, lightDir));
                float spec = pow(max(0.0, dot(nTop, halfVec)), 14.0) * 0.22;
                vec4 topCol = makeBackColor(pTop / rectSize, lambert, spec);
                float edgeHi = (1.0 - smoothstep(0.0, max(2.2 * px, 0.003), -sdTop)) * 0.14;
                topCol.rgb = clamp(topCol.rgb + highlightColor.rgb * edgeHi, 0.0, 1.0);
                topCol *= topMask;
                accum = topCol + accum * (1.0 - topCol.a);
            }
        }
    }

    fragColor = accum * qt_Opacity;
}
