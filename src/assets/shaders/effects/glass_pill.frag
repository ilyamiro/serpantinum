#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 radii;
    vec4 fillColor;
    vec4 params;
    vec4 opt;
};

const vec2 lightDir = vec2(-0.55, -0.83);

float sdRoundBox(vec2 p, vec2 b, vec4 r) {
    float rad = p.x > 0.0 ? (p.y > 0.0 ? r.z : r.y) : (p.y > 0.0 ? r.w : r.x);
    rad = min(rad, min(b.x, b.y));
    vec2 q = abs(p) - b + rad;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
}

vec3 spectrum(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.33, 0.67)));
}

void main() {
    float roleMode = params.x;
    float isLight = params.y;
    float interact = params.z;
    float rimAmt = params.w;
    float shadowAmt = opt.x;
    float glassPad = opt.y;
    float bezel = max(opt.z, 3.0);
    float isTinted = opt.w;

    vec2 halfSize = max(itemSize * 0.5 - glassPad, vec2(1.0));
    vec2 p = qt_TexCoord0 * itemSize - itemSize * 0.5;
    float dist = sdRoundBox(p, halfSize, radii);
    float coverage = clamp(0.5 - dist, 0.0, 1.0);

    float shadow = 0.0;
    if (shadowAmt > 0.01 && roleMode < 2.5) {
        float sd = sdRoundBox(p - vec2(0.0, 2.5), halfSize, radii);
        shadow = mix(0.28, 0.13, isLight) * shadowAmt * (1.0 - smoothstep(-1.5, 9.5, sd));
    }

    if (dist > 1.0) {
        fragColor = vec4(0.0, 0.0, 0.0, shadow) * qt_Opacity;
        return;
    }

    float t = max(-dist, 0.0);
    vec2 g = vec2(0.0, -1.0);
    if (t < bezel * 2.2 + 2.0) {
        const vec2 e = vec2(0.75, 0.0);
        vec2 grad = vec2(
            sdRoundBox(p + e.xy, halfSize, radii) - sdRoundBox(p - e.xy, halfSize, radii),
            sdRoundBox(p + e.yx, halfSize, radii) - sdRoundBox(p - e.yx, halfSize, radii)
        );
        if (length(grad) > 0.0001) g = normalize(grad);
    }

    vec2 L = normalize(lightDir);
    float facing = dot(g, L);
    float spec = pow(max(facing, 0.0), 1.65) + 0.52 * pow(max(-facing, 0.0), 2.3);
    float isWell = step(2.5, roleMode);
    float isAccent = step(1.5, roleMode) * (1.0 - isWell);
    float isElev = step(0.5, roleMode) * (1.0 - isAccent) * (1.0 - isWell);

    if (isWell > 0.5) {
        float topShade = exp(-t / 5.5) * max(facing, 0.0) * mix(0.22, 0.12, isLight);
        float bottomLip = exp(-t / 1.15) * pow(max(-facing, 0.0), 1.6) * mix(0.20, 0.42, isLight);
        float baseA = fillColor.a;
        vec3 baseRgb = fillColor.rgb * baseA;
        float shadeA = topShade * (1.0 - baseA * 0.4);
        float lipA = bottomLip * (0.65 + 0.35 * interact);
        float outA = clamp(baseA + shadeA * 0.45 + lipA * 0.55, 0.0, 1.0);
        vec3 outRgb = baseRgb * (1.0 - topShade * 0.5) + vec3(lipA);
        fragColor = vec4(clamp(outRgb, 0.0, 1.0) * coverage, outA * coverage) * qt_Opacity;
        return;
    }

    float rimScale = rimAmt * mix(1.0, 0.78, isLight) * (1.0 + 0.25 * isElev + 0.15 * isAccent) * (1.0 + 0.35 * interact);
    float hair = exp(-t / 1.05);
    float wide = exp(-t / 4.2);
    float rimHi = (hair * (0.09 + 0.91 * spec) + wide * 0.11 * (0.20 + spec)) * rimScale * mix(0.58, 0.44, isTinted);

    float mx = (t - bezel * 0.46) / (bezel * 0.26 + 1.0);
    float meniscus = exp(-mx * mx) * (0.04 + 0.075 * spec) * rimScale;

    float domeH = max(halfSize.y * 2.0, 12.0);
    float yNorm = clamp((p.y + halfSize.y) / domeH, 0.0, 1.0);
    float topSheen = (1.0 - smoothstep(0.0, 0.52, yNorm)) * mix(0.065, 0.11, isElev + isAccent * 0.8) * mix(1.0, 0.75, isLight);
    float bottomBounce = smoothstep(0.62, 1.0, yNorm) * exp(-t / (bezel * 0.9)) * 0.055 * (0.35 + 0.65 * max(-facing, 0.0));
    float counterShade = exp(-t / (bezel * 0.55)) * max(-facing, 0.0) * mix(0.14, 0.06, isLight);

    float fringePhase = dot(g, vec2(0.7, 0.45)) * 0.9 + t / (bezel * 1.5);
    vec3 fringe = (spectrum(fringePhase) - 0.5) * hair * spec * 0.042 * rimScale * (1.0 - isTinted * 0.5);

    float bodyA = fillColor.a;
    vec3 bodyCol = fillColor.rgb * (1.0 - counterShade + (0.05 - 0.09 * yNorm) * (1.0 - isLight * 0.5));
    vec3 bodyPremul = bodyCol * bodyA;

    vec3 hiCol = mix(vec3(1.0), mix(vec3(1.0), fillColor.rgb + 0.35, 0.32), isAccent);
    vec3 lightAdd = hiCol * (rimHi + meniscus + topSheen + bottomBounce + interact * 0.04) + fringe;
    float lightAlpha = clamp(rimHi * 0.82 + meniscus * 0.48 + topSheen * 0.35 + bottomBounce * 0.35, 0.0, 0.88);

    float finalA = clamp(bodyA + lightAlpha * (1.0 - bodyA), 0.0, 1.0);
    vec3 finalRgb = clamp(bodyPremul + lightAdd, 0.0, 1.0);

    float outA = finalA * coverage + shadow * (1.0 - coverage);
    fragColor = vec4(finalRgb * coverage, outA) * qt_Opacity;
}
