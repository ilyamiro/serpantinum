#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float time;
    float switchSweep;
    float hoverAmt;
    float cornerRadius;
    float isVertical;
    float glassMode;
    float barOpacity;
    vec4 accentColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
    vec4 baseColor;
};

const float PI = 3.141592653589793;
const float TAU = 6.283185307179586;

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec3 triSpectrum(float t, vec3 a, vec3 b, vec3 c) {
    float p = fract(t) * 3.0;
    if (p < 1.0) return mix(a, b, smoothstep(0.0, 1.0, p));
    if (p < 2.0) return mix(b, c, smoothstep(0.0, 1.0, p - 1.0));
    return mix(c, a, smoothstep(0.0, 1.0, p - 2.0));
}

void main() {
    vec2 size = max(itemSize, vec2(1.0));
    vec2 uv = qt_TexCoord0;
    vec2 p = (uv - 0.5) * size;
    float r = min(cornerRadius, min(size.x, size.y) * 0.5);
    vec2 halfBox = max(vec2(1.0), size * 0.5 - vec2(1.0));
    float d = sdRoundedBox(p, halfBox, max(0.0, r - 1.0));

    float bodyMask = smoothstep(0.75, -0.55, d);
    float outerHalo = exp(-max(0.0, d) * 1.6) * (1.0 - bodyMask);
    if (bodyMask <= 0.001 && outerHalo <= 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    float axisU = isVertical > 0.5 ? uv.y : uv.x;
    float axisV = isVertical > 0.5 ? uv.x : uv.y;

    float waveA = sin(axisU * 7.5 - time * 0.95 + sin(axisV * 4.2 + time * 0.55) * 1.15);
    float waveB = cos(axisU * 11.2 + axisV * 5.4 - time * 1.25);
    float waveC = sin((axisU - axisV * 0.45) * 14.0 + time * 0.7);
    float caustic = pow(clamp(0.5 + 0.5 * (waveA * 0.5 + waveB * 0.35 + waveC * 0.15), 0.0, 1.0), 2.0);
    float ridge = smoothstep(0.55, 0.96, caustic);

    float specPhase = axisU * 0.65 + axisV * 0.25 - time * 0.11 + waveA * 0.09;
    vec3 prismCol = triSpectrum(specPhase, accentColor.rgb, secondaryColor.rgb, tertiaryColor.rgb);

    float sweepEnv = sin(clamp(switchSweep, 0.0, 1.0) * PI);
    float sweepPos = mix(-0.3, 1.3, clamp(switchSweep, 0.0, 1.0));
    float diag = axisU + (axisV - 0.5) * 0.32;
    float sweepR = exp(-pow((diag - (sweepPos - 0.032)) * 8.5, 2.0));
    float sweepG = exp(-pow((diag - sweepPos) * 9.0, 2.0));
    float sweepB = exp(-pow((diag - (sweepPos + 0.032)) * 8.5, 2.0));
    vec3 dispersion = (accentColor.rgb * sweepR + vec3(1.0) * sweepG * 0.85 + secondaryColor.rgb * sweepB) * sweepEnv;

    float angle = atan(p.y, p.x);
    float rimPhase = angle / TAU + time * 0.15 + sweepEnv * 0.35;
    vec3 rimCol = triSpectrum(rimPhase, accentColor.rgb, secondaryColor.rgb, tertiaryColor.rgb);
    float topLight = clamp(1.0 - axisV * 1.35, 0.0, 1.0);
    float rimBand = exp(-abs(d + 0.75) * 1.55) * bodyMask;
    float innerSheen = exp(-max(0.0, -(d + 0.5)) * 0.22) * topLight * bodyMask;

    float interiorBlend = (0.15 + 0.10 * hoverAmt + 0.16 * ridge) * (glassMode > 0.5 ? 1.15 : 1.0);
    vec3 bodyRgb = mix(baseColor.rgb, prismCol, clamp(interiorBlend, 0.0, 0.52));
    bodyRgb += prismCol * ridge * (0.14 + 0.10 * hoverAmt);
    bodyRgb += vec3(1.0) * innerSheen * (0.10 + 0.08 * hoverAmt);
    bodyRgb += dispersion * 0.55;
    bodyRgb = mix(bodyRgb, mix(rimCol, vec3(1.0), 0.28 + 0.22 * topLight), rimBand * (0.72 + 0.22 * hoverAmt + 0.25 * sweepEnv));

    float baseAlpha = glassMode > 0.5 ? mix(0.42, 0.58, hoverAmt) : mix(0.76, 0.88, hoverAmt);
    float bodyAlpha = clamp(baseAlpha * clamp(barOpacity, 0.25, 1.0) + rimBand * 0.28 + sweepG * sweepEnv * 0.18, 0.0, 1.0);

    float haloAlpha = outerHalo * (0.22 + 0.22 * hoverAmt + 0.35 * sweepEnv) * clamp(barOpacity, 0.3, 1.0);
    vec3 outRgb = bodyRgb * bodyMask * bodyAlpha + rimCol * haloAlpha;
    float outA = clamp(bodyMask * bodyAlpha + haloAlpha, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(outRgb * qt_Opacity, outA);
}
