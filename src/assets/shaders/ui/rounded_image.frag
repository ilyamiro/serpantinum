#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 texSize;
    float radius;
    float expandProgress;
    float fitMargin;
    float dpr;
};

layout(binding = 1) uniform sampler2D src;

void main() {
    vec2 safeItem = max(itemSize, vec2(1.0));
    vec2 safeTex = max(texSize, vec2(1.0));
    vec2 p = qt_TexCoord0 * safeItem - safeItem * 0.5;
    vec2 h = safeItem * 0.5;
    float r = min(radius, min(h.x, h.y));
    vec2 q = abs(p) - h + r;
    float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    float cardMask = clamp(0.5 - d * max(dpr, 1.0), 0.0, 1.0);
    if (cardMask <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float itemAspect = safeItem.x / safeItem.y;
    float texAspect = safeTex.x / safeTex.y;
    vec2 cropScale = texAspect > itemAspect
        ? vec2(itemAspect / texAspect, 1.0)
        : vec2(1.0, texAspect / itemAspect);
    vec2 cropUv = (qt_TexCoord0 - 0.5) * cropScale + 0.5;
    float cropAlpha = 1.0 - expandProgress * 0.85;
    vec4 bg = texture(src, clamp(cropUv, 0.0, 1.0)) * cropAlpha;

    vec4 fg = vec4(0.0);
    if (expandProgress > 0.001) {
        vec2 innerSize = max(safeItem - vec2(2.0 * fitMargin), vec2(1.0));
        vec2 innerUv = p / innerSize + 0.5;
        float innerAspect = innerSize.x / innerSize.y;
        vec2 fitScale = texAspect > innerAspect
            ? vec2(1.0, texAspect / innerAspect)
            : vec2(innerAspect / texAspect, 1.0);
        vec2 fitUv = (innerUv - 0.5) * fitScale + 0.5;
        if (fitUv.x >= 0.0 && fitUv.x <= 1.0 && fitUv.y >= 0.0 && fitUv.y <= 1.0) {
            fg = texture(src, clamp(fitUv, 0.0, 1.0)) * expandProgress;
        }
    }

    vec4 outCol = fg + bg * (1.0 - fg.a);
    fragColor = outCol * (cardMask * qt_Opacity);
}
