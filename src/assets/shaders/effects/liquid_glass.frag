#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec4 radii;
    vec4 tintColor;
    float bezel;
    float thickness;
    float ior;
    float dispersion;
    float frost;
    float rim;
    float saturation;
    float tintAmount;
    vec4 srcRect;
    vec2 cursor;
    float hover;
    float clear;
    float glassPad;
    float shadowAmt;
    float energy;
    float morph;
    float motion;
    vec4 sampleBounds;
    float unpremul;
    vec4 fieldInfo;
    vec4 fs0;
    vec4 fs1;
    vec4 fs2;
    vec4 fs3;
    vec4 fs4;
    vec4 fs5;
    vec4 fr0;
    vec4 fr1;
    vec4 fr2;
    vec4 fr3;
    vec4 fr4;
    vec4 fr5;
    vec4 fk0;
    vec4 fk1;
    vec4 fo0;
    vec4 fo1;
};

layout(binding = 1) uniform sampler2D src;

const int TAPS = 16;
const float GOLDEN = 2.39996323;
const float LENS_ZOOM = 0.028;
const float LENS_FULL = 150.0;
const float LENS_NONE = 420.0;
const float FRESNEL = 0.44;
const float INNER_SHADOW = 0.07;
const float BROAD_SPEC = 0.14;
const float GRAIN = 0.003;
const vec2 lightDir = vec2(-0.55, -0.83);

float sdRoundBox(vec2 p, vec2 b, vec4 r) {
    float rad = p.x > 0.0 ? (p.y > 0.0 ? r.z : r.y) : (p.y > 0.0 ? r.w : r.x);
    rad = min(rad, min(b.x, b.y));
    vec2 q = abs(p) - b + rad;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
}

float sdfCard(vec2 p) {
    return sdRoundBox(p, itemSize * 0.5 - glassPad, radii);
}

float sdShape(vec2 p, vec4 s, vec4 r) {
    if (s.z <= 0.0 || s.w <= 0.0) return 1e9;
    vec2 h = s.zw * 0.5;
    return sdRoundBox(p - (s.xy + h), h, r);
}

float smin(float a, float b, float k) {
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

vec2 screenPos(vec2 p) {
    return fieldInfo.zw + p + itemSize * 0.5;
}

vec4 pairK0;
vec4 pairK1;
vec4 pairK2;
vec4 pairK3;
vec4 pairX0;
vec4 pairX1;
vec4 pairX2;
vec4 pairX3;
vec4 ownX0;
vec2 ownX1;
vec4 upX0;
vec2 upX1;

float pairRadius(float ka, float kb, vec4 sa, vec4 sb) {
    return min(max(ka, kb), min(min(sa.z, sa.w), min(sb.z, sb.w)));
}

void prepareField() {
    ownX0 = step(vec4(1.5), fo0) * 1e9;
    ownX1 = step(vec2(1.5), fo1.xy) * 1e9;
    upX0 = (1.0 - vec4(greaterThan(fo0, vec4(0.5))) * vec4(lessThan(fo0, vec4(1.5)))) * 1e9;
    upX1 = (1.0 - vec2(greaterThan(fo1.xy, vec2(0.5))) * vec2(lessThan(fo1.xy, vec2(1.5)))) * 1e9;
    pairK0 = vec4(pairRadius(fk0.x, fk0.y, fs0, fs1), pairRadius(fk0.x, fk0.z, fs0, fs2), pairRadius(fk0.x, fk0.w, fs0, fs3), pairRadius(fk0.x, fk1.x, fs0, fs4));
    pairK1 = vec4(pairRadius(fk0.x, fk1.y, fs0, fs5), pairRadius(fk0.y, fk0.z, fs1, fs2), pairRadius(fk0.y, fk0.w, fs1, fs3), pairRadius(fk0.y, fk1.x, fs1, fs4));
    pairK2 = vec4(pairRadius(fk0.y, fk1.y, fs1, fs5), pairRadius(fk0.z, fk0.w, fs2, fs3), pairRadius(fk0.z, fk1.x, fs2, fs4), pairRadius(fk0.z, fk1.y, fs2, fs5));
    pairK3 = vec4(pairRadius(fk0.w, fk1.x, fs3, fs4), pairRadius(fk0.w, fk1.y, fs3, fs5), pairRadius(fk1.x, fk1.y, fs4, fs5), 0.0);
    pairX0 = vec4(max(ownX0.x, ownX0.y), max(ownX0.x, ownX0.z), max(ownX0.x, ownX0.w), max(ownX0.x, ownX1.x));
    pairX1 = vec4(max(ownX0.x, ownX1.y), max(ownX0.y, ownX0.z), max(ownX0.y, ownX0.w), max(ownX0.y, ownX1.x));
    pairX2 = vec4(max(ownX0.y, ownX1.y), max(ownX0.z, ownX0.w), max(ownX0.z, ownX1.x), max(ownX0.z, ownX1.y));
    pairX3 = vec4(max(ownX0.w, ownX1.x), max(ownX0.w, ownX1.y), max(ownX1.x, ownX1.y), 0.0);
}

float sdUnionBox(vec2 q, vec4 sa, vec4 sb) {
    vec2 lo = min(sa.xy, sb.xy);
    vec2 hi = max(sa.xy + sa.zw, sb.xy + sb.zw);
    vec2 h = (hi - lo) * 0.5;
    vec2 d = abs(q - (lo + h)) - h;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

void blendPair(vec2 q, vec4 sa, vec4 sb, float a, float b, float k, float x, inout float all, inout float own, inout float deep) {
    if (k <= 0.0) return;
    float hi = max(a, b);
    if (hi < k) {
        float s = max(smin(a, b, k), sdUnionBox(q, sa, sb));
        all = min(all, s);
        own = min(own, s + x);
    }
    float kIn = k + 3.0 * bezel;
    if (hi < kIn) deep = min(deep, max(smin(a, b, kIn), sdUnionBox(q, sa, sb)));
}

void fieldEval(vec2 p, out float dist, out float selfDist, out float cover, out float upMask) {
    vec2 q = screenPos(p);
    float d0 = sdShape(q, fs0, fr0);
    float d1 = sdShape(q, fs1, fr1);
    float d2 = sdShape(q, fs2, fr2);
    float d3 = sdShape(q, fs3, fr3);
    float d4 = sdShape(q, fs4, fr4);
    float d5 = sdShape(q, fs5, fr5);
    vec4 selfX0 = step(vec4(0.5), fo0) * 1e9;
    vec2 selfX1 = step(vec2(0.5), fo1.xy) * 1e9;
    selfDist = min(min(min(d0 + selfX0.x, d1 + selfX0.y), min(d2 + selfX0.z, d3 + selfX0.w)), min(d4 + selfX1.x, d5 + selfX1.y));
    float all = min(min(min(d0, d1), min(d2, d3)), min(d4, d5));
    float own = min(min(min(d0 + ownX0.x, d1 + ownX0.y), min(d2 + ownX0.z, d3 + ownX0.w)), min(d4 + ownX1.x, d5 + ownX1.y));
    float up = min(min(min(d0 + upX0.x, d1 + upX0.y), min(d2 + upX0.z, d3 + upX0.w)), min(d4 + upX1.x, d5 + upX1.y));
    float deep = 1e9;
    blendPair(q, fs0, fs1, d0, d1, pairK0.x, pairX0.x, all, own, deep);
    blendPair(q, fs0, fs2, d0, d2, pairK0.y, pairX0.y, all, own, deep);
    blendPair(q, fs0, fs3, d0, d3, pairK0.z, pairX0.z, all, own, deep);
    blendPair(q, fs0, fs4, d0, d4, pairK0.w, pairX0.w, all, own, deep);
    blendPair(q, fs0, fs5, d0, d5, pairK1.x, pairX1.x, all, own, deep);
    blendPair(q, fs1, fs2, d1, d2, pairK1.y, pairX1.y, all, own, deep);
    blendPair(q, fs1, fs3, d1, d3, pairK1.z, pairX1.z, all, own, deep);
    blendPair(q, fs1, fs4, d1, d4, pairK1.w, pairX1.w, all, own, deep);
    blendPair(q, fs1, fs5, d1, d5, pairK2.x, pairX2.x, all, own, deep);
    blendPair(q, fs2, fs3, d2, d3, pairK2.y, pairX2.y, all, own, deep);
    blendPair(q, fs2, fs4, d2, d4, pairK2.z, pairX2.z, all, own, deep);
    blendPair(q, fs2, fs5, d2, d5, pairK2.w, pairX2.w, all, own, deep);
    blendPair(q, fs3, fs4, d3, d4, pairK3.x, pairX3.x, all, own, deep);
    blendPair(q, fs3, fs5, d3, d5, pairK3.y, pairX3.y, all, own, deep);
    blendPair(q, fs4, fs5, d4, d5, pairK3.z, pairX3.z, all, own, deep);
    dist = all < 0.0 ? min(all, deep) : all;
    cover = max(clamp(0.5 - own, 0.0, 1.0) - clamp(0.5 - up, 0.0, 1.0), 0.0);
    upMask = clamp(0.5 + up, 0.0, 1.0);
}

float sdf(vec2 p) {
    if (fieldInfo.x > 0.5) {
        float d;
        float od;
        float c;
        float u;
        fieldEval(p, d, od, c, u);
        return d;
    }
    return sdfCard(p);
}

float shadowSdf(vec2 p) {
    if (fieldInfo.x > 0.5) {
        float d;
        float od;
        float c;
        float u;
        fieldEval(p, d, od, c, u);
        return od;
    }
    return sdfCard(p);
}

vec4 fetchLod4(vec2 p, float lod) {
    vec2 uv = clamp((p + itemSize * 0.5) / itemSize, max(vec2(0.001), sampleBounds.xy), min(vec2(0.999), sampleBounds.zw));
    vec4 c = textureLod(src, srcRect.xy + uv * srcRect.zw, lod);
    return unpremul > 0.5 ? c : vec4(c.rgb, 1.0);
}

float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

vec3 spectrum(float x) {
    return 0.5 + 0.5 * cos(6.2831853 * (x + vec3(0.0, 0.33, 0.67)));
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float blurLod(float rad, int taps) {
    float R = max(rad, 0.5) * 0.92;
    float gap = R * sqrt(3.14159265 / float(taps));
    return clamp(log2(max(gap, 1.0)) + 0.15, 0.0, 6.0);
}

vec3 resolveSample(vec4 c, vec3 backing, float isPureLens) {
    if (isPureLens > 0.5) {
        return c.rgb + backing * max(0.0, 1.0 - c.a);
    }
    return c.a > 1e-4 ? c.rgb / c.a : vec3(0.0);
}

vec3 blurredAt(vec2 p, float rad, float lod, int taps, vec3 backing, float isPureLens) {
    float R = max(rad, 0.5) * 0.92;
    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    vec4 acc = vec4(0.0);
    float wsum = 0.0;
    for (int i = 0; i < TAPS; ++i) {
        if (i >= taps) break;
        float fi = float(i) + 0.5;
        float r = sqrt(fi / float(taps));
        float a = fi * GOLDEN + rot;
        float w = exp(-2.0 * r * r);
        acc += fetchLod4(p + vec2(cos(a), sin(a)) * r * R, lod) * w;
        wsum += w;
    }
    if (isPureLens > 0.5) {
        vec4 avg = wsum > 1e-4 ? acc / wsum : vec4(0.0);
        return avg.rgb + backing * max(0.0, 1.0 - avg.a);
    }
    return acc.a > 1e-4 * wsum ? acc.rgb / acc.a : vec3(0.0);
}

vec2 displacement(vec3 normal, float index, float travel) {
    vec3 r = refract(vec3(0.0, 0.0, -1.0), normal, 1.0 / index);
    return r.xy / max(-r.z, 0.22) * travel;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize - itemSize * 0.5;
    float dist;
    float coverage;
    float upMask = 1.0;
    if (fieldInfo.x > 0.5) {
        float ownDist;
        prepareField();
        fieldEval(p, dist, ownDist, coverage, upMask);
        if (coverage <= 0.0 && shadowAmt <= 0.0) {
            fragColor = vec4(0.0);
            return;
        }
    } else {
        dist = sdfCard(p);
        coverage = clamp(0.5 - dist, 0.0, 1.0);
    }

    vec3 tcol = tintColor.rgb;
    float tintLuma = dot(tcol, vec3(0.2126, 0.7152, 0.0722));
    float isLight = step(0.5, tintLuma);
    float pureLens = clear * (1.0 - smoothstep(0.0, 0.04, tintAmount));

    float shadow = 0.0;
    if (shadowAmt > 0.0 && upMask > 0.01) {
        if (pureLens > 0.5) {
            float sd = shadowSdf(p - vec2(0.0, 1.0));
            shadow = 0.20 * shadowAmt * (1.0 - smoothstep(-0.5, 4.0, sd)) * upMask;
        } else {
            float dKey = shadowSdf(p - vec2(0.0, 9.0));
            float dAmb = shadowSdf(p - vec2(0.0, 1.0));
            float sKey = 1.0 - smoothstep(-2.0, 28.0, dKey);
            float sAmb = 1.0 - smoothstep(-1.0, 4.0, dAmb);
            float keyA = mix(0.22, 0.11, isLight) * sKey * sKey;
            float ambA = mix(0.12, 0.06, isLight) * sAmb;
            shadow = clamp((keyA + ambA) * shadowAmt * upMask, 0.0, 0.42);
        }
    }
    if (dist > 1.0 || coverage <= 0.001) {
        fragColor = vec4(0.0, 0.0, 0.0, shadow) * qt_Opacity;
        return;
    }

    float t = max(-dist, 0.0);
    float maxR = max(max(radii.x, radii.y), max(radii.z, radii.w));
    float bz = bezel <= 0.01 ? 0.0 : (fieldInfo.x > 0.5 ? bezel : min(bezel, maxR));
    bool hasBezel = bz > 0.01;

    vec2 g = vec2(0.0, -1.0);
    if (t < max(bz, 4.0) + 2.0) {
        const vec2 e = vec2(0.75, 0.0);
        vec2 grad = vec2(sdf(p + e.xy) - sdf(p - e.xy), sdf(p + e.yx) - sdf(p - e.yx));
        if (length(grad) > 0.0001) g = normalize(grad);
    }

    vec2 toCursor = cursor - itemSize * 0.5 - p;
    float cd = length(toCursor);
    float reach = max(44.0, min(itemSize.x, itemSize.y) * 0.55) * (1.0 + 0.35 * morph);
    float near = hover * exp(-cd * cd / (2.0 * reach * reach));
    float sigma = reach * 0.55;
    float bulgeH = hasBezel
        ? hover * exp(-cd * cd / (2.0 * sigma * sigma)) * mix(0.10, 0.05, pureLens) * (1.0 + 1.1 * morph + 0.8 * motion) * thickness
        : 0.0;
    vec2 bulge = bulgeH * toCursor / (sigma * sigma);

    float u = hasBezel ? clamp(t / bz, 0.0, 1.0) : 1.0;
    float om = 1.0 - u;
    float ease = om * om * om;
    float om4 = om * om * om * om;
    float slope = hasBezel ? min((om * om * om) / pow(max(1.0 - om4, 1e-3), 0.72), 4.8) : 0.0;

    vec3 normal = normalize(vec3(g * slope - bulge, 1.0));
    float th = hasBezel
        ? thickness * mix(mix(1.05, 1.25, clear), 0.78, pureLens) * (1.0 + 0.08 * near + mix(0.32, 0.18, pureLens) * energy + mix(0.35, 0.22, pureLens) * motion)
        : 0.0;

    float warpK = 1.0 + mix(0.35, 0.20, pureLens) * motion + mix(0.20, 0.12, pureLens) * energy;
    vec2 warp = hasBezel ? (-g * ease * bz * mix(mix(0.22, 0.30, clear), 0.10, pureLens) * warpK) : vec2(0.0);
    vec2 dG = hasBezel ? (displacement(normal, ior, th) + warp) : vec2(0.0);

    float spread = hasBezel
        ? dispersion * ease * (1.0 + mix(1.4, 0.65, pureLens) * motion + mix(0.35, 0.25, pureLens) * energy)
        : 0.0;
    vec2 dR = dG * (1.0 + spread);
    vec2 dB = dG * (1.0 - spread);

    float rad = hasBezel
        ? frost * mix(mix(0.55, 0.28, clear), 1.0, smoothstep(0.0, bz, t))
        : frost;
    vec2 glassSize = itemSize - 2.0 * glassPad;
    vec2 zq = p / max(glassSize * 0.5, vec2(1.0));
    float zr = clamp(length(zq), 0.0, 1.0);
    float zoomAmt = pureLens > 0.5
        ? (0.025 + 0.03 * clamp(energy, 0.0, 1.0) + 0.02 * motion)
        : (hasBezel ? (LENS_ZOOM * mix(0.5, 1.0, clear) + 0.05 * clamp(energy, 0.0, 1.0) + 0.035 * motion) : 0.0);
    float lensK = 1.0 - smoothstep(LENS_FULL, LENS_NONE, max(glassSize.x, glassSize.y) * 0.5);
    vec2 ps = p + (p * (1.0 - zoomAmt * (1.0 - zr * zr)) - p) * lensK;

    int taps = frost <= 2.0 ? 8 : TAPS;
    float lod = blurLod(rad, taps);
    vec3 col = blurredAt(ps + dG, rad, lod, taps, tcol, pureLens);
    if (hasBezel && spread > 0.005 && dot(dG, dG) > 0.35) {
        vec4 cR = fetchLod4(ps + dR, lod + 0.4);
        vec4 cB = fetchLod4(ps + dB, lod + 0.4);
        if (pureLens > 0.5) {
            vec3 rRes = resolveSample(cR, tcol, pureLens);
            vec3 bRes = resolveSample(cB, tcol, pureLens);
            col.r = mix(col.r, rRes.r, 0.55);
            col.b = mix(col.b, bRes.b, 0.55);
        } else {
            if (cR.a > 0.05) col.r = mix(col.r, cR.r / cR.a, 0.45);
            if (cB.a > 0.05) col.b = mix(col.b, cB.b / cB.a, 0.45);
        }
    }

    float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(l), col, saturation);
    l = dot(col, vec3(0.2126, 0.7152, 0.0722));

    vec2 cursorDir = cd > 0.001 ? toCursor / cd : normalize(lightDir);
    vec2 L = normalize(mix(normalize(lightDir), cursorDir, hover * 0.25));
    float facing = dot(g, L);
    float topLeft = pow(max(facing, 0.0), 2.2);
    float botRight = pow(max(-facing, 0.0), 2.6);

    float fres = hasBezel ? pow(1.0 - normal.z, 1.8) : 0.0;
    if (fres > 0.002) {
        vec4 e = fetchLod4(p + g * (t + bz * 1.1), min(lod + 2.0, 6.0));
        vec3 env = pureLens > 0.5 ? resolveSample(e, tcol, pureLens) : (e.a > 1e-3 ? e.rgb / e.a : col);
        env = env * 1.08 + 0.02;
        col = mix(col, env, clamp(fres * FRESNEL * mix(1.0, 0.55, pureLens) * (0.30 + 0.70 * max(facing, 0.0)), 0.0, 0.35));
    }

    vec3 darkVeil = mix(vec3(0.08, 0.09, 0.13), tcol, 0.48);
    vec3 lightVeil = mix(vec3(0.96, 0.97, 0.99), tcol, 0.35);

    vec3 body = col;
    if (pureLens < 0.5) {
        if (isLight < 0.5) {
            float hiDamp = 1.0 / (1.0 + max(0.0, l - 0.58) * 0.45);
            vec3 regCol = col * hiDamp;
            float regDarkA = clamp(tintAmount * 0.85 + 0.16 * smoothstep(0.42, 0.94, l), 0.06, 0.44);
            float clrDarkA = clamp(tintAmount * 0.45 + 0.14 * smoothstep(0.46, 0.95, l), 0.03, 0.24);
            body = mix(regCol, darkVeil, mix(regDarkA, clrDarkA, clear));
        } else {
            float regLift = clamp(0.32 + tintAmount * 0.44 + 0.22 * smoothstep(0.14, 0.80, 1.0 - l), 0.34, 0.68);
            float clrLift = clamp(0.16 + tintAmount * 0.36 + 0.20 * smoothstep(0.18, 0.84, 1.0 - l), 0.18, 0.48);
            body = mix(col, lightVeil, mix(regLift, clrLift, clear));
        }
    }

    vec3 premul = body;
    if (hasBezel) {
        float counter = exp(-t / max(bz * 0.55, 2.0)) * max(-facing, 0.0);
        body *= 1.0 - INNER_SHADOW * counter * mix(1.0, 0.35, isLight);

        float hair = exp(-t / 1.05);
        float wide = exp(-t / 3.8);
        float dirRim = 0.55 * topLeft + 0.26 * botRight + 0.08;
        float rimScale = rim * mix(1.0, 0.66, isLight) * mix(1.0, 1.18, clear);
        float edgeHi = (hair * dirRim + wide * 0.075 * (0.25 + topLeft)) * rimScale * (1.0 + 0.30 * near + mix(0.50, 0.22, pureLens) * energy);
        float broad = exp(-t / max(bz * 0.44, 2.0)) * pow(max(facing, 0.0), 2.2) * BROAD_SPEC * rimScale * (1.0 + 0.30 * near);
        float mx = (t - bz * 0.48) / (bz * 0.24 + 1.0);
        float men = exp(-mx * mx) * 0.045 * (0.35 + topLeft + 0.4 * botRight) * rimScale * (1.0 - pureLens * 0.65);

        vec3 fringe = vec3(0.0);
        if (pureLens < 0.5 && t < bz * 1.6) {
            float fb = (t - bz * 0.38) / (bz * 0.24 + 1.0);
            float fringeBand = exp(-fb * fb) * ease;
            float fringePhase = dot(g, vec2(0.7, 0.45)) * 0.9 + t / (bz * 1.6);
            fringe = (spectrum(fringePhase) - 0.5) * fringeBand * (0.025 + 0.04 * topLeft) * rimScale * (1.0 + 1.5 * motion);
        }

        float topFactor = fieldInfo.x > 0.5
            ? max(-g.y, 0.0) * (1.0 - smoothstep(0.0, max(bz * 1.4, 6.0), t))
            : (1.0 - smoothstep(0.0, max(glassSize.y * 0.26, 12.0), p.y + glassSize.y * 0.5));
        float topSheen = topFactor * 0.028 * mix(1.0, 0.55, isLight);
        float cursorGlow = near * hover * 0.036 * mix(1.0, 0.42, isLight);
        float lensGlow = pureLens * (0.02 + 0.025 * clamp(energy, 0.0, 1.0));
        premul = body + vec3(edgeHi + broad + men + topSheen + cursorGlow + lensGlow + energy * mix(0.022, 0.01, pureLens)) + fringe;
    } else {
        float edgeLine = exp(-t / 0.85);
        premul = isLight < 0.5 ? (body + vec3(edgeLine * 0.12)) : (body * (1.0 - edgeLine * 0.08));
    }

    float gn = hash12(gl_FragCoord.xy) + hash12(gl_FragCoord.xy * 1.7 + 17.0) - 1.0;
    premul += vec3(gn * GRAIN);

    float a = coverage * qt_Opacity;
    float outA = coverage + shadow * (1.0 - coverage);
    fragColor = vec4(clamp(premul, 0.0, 1.0) * a, outA * qt_Opacity);
}
