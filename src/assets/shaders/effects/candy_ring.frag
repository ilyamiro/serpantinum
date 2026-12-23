#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o candy_ring.frag.qsb candy_ring.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 pathRect;
    float pathRadius;
    float lineWidth;
    float dash;
    float startOffset;
    vec4 stripeColor;
    vec4 creamColor;
};

const float HALF_PI = 1.5707963;

void main() {
    vec2 p = qt_TexCoord0 * itemSize - pathRect.xy;
    float W = pathRect.z;
    float H = pathRect.w;
    float R = clamp(pathRadius, 0.0, min(W, H) * 0.5);
    vec2 c = vec2(W, H) * 0.5;

    vec2 q = abs(p - c) - c + vec2(R);
    float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - R;
    float cov = clamp(lineWidth * 0.5 - abs(sd) + 0.5, 0.0, 1.0);
    if (cov <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float A = HALF_PI * R;
    float Lt = W - 2.0 * R;
    float Lr = H - 2.0 * R;
    bool inX = p.x >= R && p.x <= W - R;
    bool inY = p.y >= R && p.y <= H - R;
    float s;
    if (!inX && !inY) {
        vec2 cc = vec2(p.x < c.x ? R : W - R, p.y < c.y ? R : H - R);
        vec2 d = p - cc;
        if (p.x < c.x && p.y < c.y) s = R * atan(-d.y, -d.x);
        else if (p.y < c.y) s = A + Lt + R * atan(d.x, -d.y);
        else if (p.x >= c.x) s = 2.0 * A + Lt + Lr + R * atan(d.y, d.x);
        else s = 3.0 * A + 2.0 * Lt + Lr + R * atan(-d.x, d.y);
    } else {
        float dt = p.y;
        float db = H - p.y;
        float dl = p.x;
        float dr = W - p.x;
        bool horiz = inX && (!inY || min(dt, db) <= min(dl, dr));
        if (horiz) {
            if (p.y < c.y) s = A + (p.x - R);
            else s = 3.0 * A + Lt + Lr + (W - R - p.x);
        } else {
            if (p.x >= c.x) s = 2.0 * A + Lt + (p.y - R);
            else s = 4.0 * A + 2.0 * Lt + Lr + (H - R - p.y);
        }
    }

    float period = 2.0 * dash;
    float f = mod(s - startOffset, period);
    float dd = f < dash ? min(f, dash - f) : -min(f - dash, period - f);
    float on = clamp(dd + 0.5, 0.0, 1.0);

    vec4 col = mix(creamColor, stripeColor, on);
    float a = col.a * cov * qt_Opacity;
    fragColor = vec4(col.rgb * a, a);
}
