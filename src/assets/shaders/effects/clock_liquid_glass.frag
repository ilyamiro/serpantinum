#version 440
// Liquid glass for glyph strokes (desktop clock), Convx x Apple style.
// Refraction band / colour split / rim math ported from Kyant0/AndroidLiquidGlass
// (https://github.com/Kyant0/AndroidLiquidGlass), Apache-2.0.
// Glyphs have no closed-form SDF, so the edge normal and depth come from a blurred copy of the glyph mask.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float band;    // refraction band depth in px from the rim
    float amount;  // max inward pull in px
    float ca;      // colour split
    float frost;   // whiten toward frosted white
    float smoke;   // darken toward #171717
    float sat;     // vibrancy
    float rimA;    // rim + inner glow strength
    float spec;    // top-left specular sheen
};

layout(binding = 1) uniform sampler2D bg;        // wallpaper behind this item, same rect
layout(binding = 2) uniform sampler2D mask;      // sharp glyph coverage
layout(binding = 3) uniform sampler2D heightTex; // blurred glyph coverage (bevel height)

vec3 bgAt(vec2 px) { return texture(bg, clamp(px / itemSize, vec2(0.0), vec2(1.0))).rgb; }
float hAt(vec2 uv) { return texture(heightTex, uv).a; }

void main() {
    vec2 uv = qt_TexCoord0;
    float m = texture(mask, uv).a;
    if (m < 0.004) { fragColor = vec4(0.0); return; }

    vec2 e = 1.5 / itemSize, px = uv * itemSize;
    float h = hAt(uv);
    vec2 grad = vec2(hAt(uv + vec2(e.x, 0.0)) - hAt(uv - vec2(e.x, 0.0)),
                     hAt(uv + vec2(0.0, e.y)) - hAt(uv - vec2(0.0, e.y))) / 3.0;
    float gl = length(grad);
    vec2 n = gl > 1e-5 ? -grad / gl : vec2(0.0, -1.0);         // outward edge normal
    float t = clamp((h - 0.5) / max(gl, 1e-4), 0.0, 4.0 * band); // ~px inside the edge

    // Kyant circular band, sampled inward, with chromatic split along the normal
    vec2 off = vec2(0.0), dsp = vec2(0.0);
    if (t < band) {
        float x = 1.0 - t / band;
        float d = (1.0 - sqrt(max(0.0, 1.0 - x * x))) * -amount;
        off = d * n;
        dsp = d * n * ca;
    }
    vec3 col = vec3(bgAt(px + off + dsp).r, bgAt(px + off).g, bgAt(px + off - dsp).b);

    float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(l), col, sat);
    col = mix(col, vec3(23.0 / 255.0), smoke);
    col = mix(col, vec3(1.0), frost);

    // thick-glass edge: 1px ring lit at 45 deg, soft inner glow, sheen on the upper-left faces
    float L = abs(dot(n, vec2(0.7071)));
    float ring = (1.0 - smoothstep(0.6, 1.8, t)) * (0.35 + 0.65 * L) * rimA;
    float glow = exp(-t / 3.2) * (0.35 + 0.65 * max(L, abs(n.y))) * rimA * 0.45;
    float sheen = pow(max(0.0, dot(n, vec2(-0.6, -0.8))), 3.0) * exp(-t / 9.0) * spec;
    // glass thickness: the faces turned away from the light sit a little darker
    float shade = exp(-t / 7.0) * pow(max(0.0, dot(n, vec2(0.6, 0.8))), 1.5) * 0.22;
    col *= 1.0 - shade;
    col += vec3(0.96) * clamp(ring + glow + sheen, 0.0, 1.0);

    fragColor = vec4(col, 1.0) * m * qt_Opacity;
}
