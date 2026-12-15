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

void main() {
    float roleMode = params.x;
    float isLight = params.y;
    float interact = params.z;
    float rimAmt = params.w;
    float shadowAmt = opt.x;
    float glassPad = opt.y;
    float bezel = max(opt.z, 3.0);
    float isTinted = opt.w;

    float isThumb = step(3.5, roleMode);
    float isWell = step(2.5, roleMode) * (1.0 - isThumb);
    float isAccent = step(1.5, roleMode) * (1.0 - step(2.5, roleMode));
    float isElev = step(0.5, roleMode) * (1.0 - step(1.5, roleMode));

    vec2 halfSize = max(itemSize * 0.5 - glassPad, vec2(1.0));
    vec2 p = qt_TexCoord0 * itemSize - itemSize * 0.5;
    float dist = sdRoundBox(p, halfSize, radii);
    float coverage = clamp(0.5 - dist, 0.0, 1.0);

    float shadow = 0.0;
    if (shadowAmt > 0.01 && isThumb > 0.5) {
        float sd = sdRoundBox(p - vec2(0.0, 1.0), halfSize, radii);
        shadow = 0.20 * shadowAmt * (1.0 - smoothstep(-0.5, 3.5, sd));
    }

    if (dist > 1.0) {
        fragColor = vec4(0.0, 0.0, 0.0, shadow) * qt_Opacity;
        return;
    }

    float t = max(-dist, 0.0);
    vec2 g = vec2(0.0, -1.0);
    if (t < bezel * 2.0 + 2.0) {
        const vec2 e = vec2(0.75, 0.0);
        vec2 grad = vec2(
            sdRoundBox(p + e.xy, halfSize, radii) - sdRoundBox(p - e.xy, halfSize, radii),
            sdRoundBox(p + e.yx, halfSize, radii) - sdRoundBox(p - e.yx, halfSize, radii)
        );
        if (length(grad) > 0.0001) g = normalize(grad);
    }

    vec2 L = normalize(lightDir);
    float facing = dot(g, L);
    float topLeft = pow(max(facing, 0.0), 2.2);
    float botRight = pow(max(-facing, 0.0), 2.6);

    if (isWell > 0.5) {
        float topShade = exp(-t / 4.5) * max(facing, 0.0) * mix(0.18, 0.10, isLight);
        float bottomLip = exp(-t / 1.0) * botRight * mix(0.16, 0.28, isLight) * (0.75 + 0.25 * interact);
        float baseA = fillColor.a;
        vec3 baseRgb = fillColor.rgb;
        float shadeA = topShade * (1.0 - baseA * 0.45);
        float lipA = bottomLip * 0.55;
        float outA = clamp(baseA + shadeA * 0.40 + lipA, 0.0, 1.0);
        vec3 outRgb = clamp(baseRgb * (1.0 - topShade * 0.45) + vec3(lipA), 0.0, outA);
        fragColor = vec4(outRgb * coverage, outA * coverage) * qt_Opacity;
        return;
    }

    float domeH = max(halfSize.y * 2.0, 12.0);
    float yNorm = clamp((p.y + halfSize.y) / domeH, 0.0, 1.0);
    float hair = exp(-t / 0.95);
    float bodyA = fillColor.a;

    if (isThumb > 0.5) {
        vec3 bodyPremul = fillColor.rgb * (1.0 - 0.025 * yNorm);
        float rimHi = hair * (0.28 * topLeft + 0.14 * botRight) * rimAmt * mix(1.0, 0.65, isLight);
        float sheen = (1.0 - smoothstep(0.0, 0.45, yNorm)) * 0.04 * (1.0 + 0.5 * interact);
        float lightAmt = rimHi + sheen + interact * 0.04;
        float finalA = clamp(bodyA + lightAmt * (1.0 - bodyA), 0.0, 1.0);
        vec3 finalRgb = clamp(bodyPremul + vec3(lightAmt), 0.0, finalA);
        float outA = finalA * coverage + shadow * (1.0 - coverage);
        fragColor = vec4(finalRgb * coverage, outA) * qt_Opacity;
        return;
    }

    vec3 straightCol = bodyA > 1e-4 ? clamp(fillColor.rgb / bodyA, 0.0, 1.0) : vec3(0.0);
    float dirRim = 0.35 * topLeft + 0.18 * botRight;
    float rimScale = rimAmt * mix(1.0, 0.62, isLight) * (1.0 + 0.12 * isElev + 0.08 * isAccent) * (1.0 + 0.25 * interact) * mix(1.0, 0.85, isTinted);
    float rimHi = hair * dirRim * rimScale;
    float topSheen = (1.0 - smoothstep(0.0, 0.48, yNorm)) * mix(0.032, 0.055, isAccent) * mix(1.0, 0.45, isLight);

    vec3 bodyPremul = fillColor.rgb * (1.0 + (0.025 - 0.04 * yNorm) * (1.0 - isLight * 0.5));
    vec3 hiCol = mix(vec3(1.0), mix(vec3(1.0), min(vec3(1.0), straightCol + 0.35), 0.28), isAccent);
    float lightAmt = rimHi + topSheen + interact * 0.055;

    float finalA = clamp(bodyA + lightAmt * (1.0 - bodyA), 0.0, 1.0);
    vec3 finalRgb = clamp(bodyPremul + hiCol * lightAmt, 0.0, finalA);

    fragColor = vec4(finalRgb * coverage, finalA * coverage) * qt_Opacity;
}
