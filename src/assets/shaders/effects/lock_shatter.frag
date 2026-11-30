#version 440
// After editing, rebuild the .qsb next to it (qsb comes with qt6-shadertools):
// qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o lock_shatter.frag.qsb lock_shatter.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float reveal;
    float seed;
    vec4 rimColor;
    vec4 crackColor;
    vec4 shadowColor;
};

layout(binding = 1) uniform sampler2D source;

const float TAU = 6.283185307179586;
const float GRID_SCALE = 8.2;
const float WARP_K = 2.1;
const float GRAVITY = 3.55;

float hash1(float n) {
    return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

vec2 hash22(vec2 p) {
    return vec2(
        fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123),
        fract(sin(dot(p, vec2(269.5, 183.3))) * 43758.5453123)
    );
}

vec2 toWarped(vec2 pos, vec2 impact) {
    vec2 d = pos - impact;
    float r = length(d);
    if (r < 1e-5) return vec2(0.0);
    float rw = log(1.0 + WARP_K * r) / WARP_K;
    return d * (rw / r);
}

vec2 fromWarped(vec2 w, vec2 impact) {
    float rw = length(w);
    if (rw < 1e-5) return impact;
    float r = (exp(WARP_K * rw) - 1.0) / WARP_K;
    return impact + w * (r / rw);
}

vec2 cellSiteW(vec2 cell, float s) {
    vec2 j = hash22(cell + vec2(s * 37.3, s * 19.7));
    return cell + 0.14 + 0.72 * j;
}

float cellVoronoiEdge(vec2 wq, vec2 cell, vec2 siteC, float s) {
    float minEdge = 1e5;
    for (int ny = -1; ny <= 1; ny++) {
        for (int nx = -1; nx <= 1; nx++) {
            if (nx == 0 && ny == 0) continue;
            vec2 nb = cell + vec2(float(nx), float(ny));
            vec2 siteN = cellSiteW(nb, s);
            vec2 diff = siteN - siteC;
            float len = length(diff);
            if (len < 1e-5) continue;
            vec2 mid = 0.5 * (siteC + siteN);
            float ed = dot(mid - wq, diff / len);
            minEdge = min(minEdge, ed);
        }
    }
    return minEdge;
}

vec2 invertShard(vec2 pos, vec2 center, vec2 disp, float scale, float rot, vec2 tiltAxis, float cosTilt) {
    vec2 rel = (pos - center - disp) / scale;
    float cr = cos(-rot);
    float sr = sin(-rot);
    rel = vec2(cr * rel.x - sr * rel.y, sr * rel.x + cr * rel.y);
    float along = dot(rel, tiltAxis);
    vec2 tiltPerp = vec2(-tiltAxis.y, tiltAxis.x);
    float across = dot(rel, tiltPerp) / cosTilt;
    return center + tiltAxis * along + tiltPerp * across;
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
    vec2 pos = vec2(uv.x * aspect, uv.y);

    vec2 impactUV = vec2(
        mix(0.28, 0.72, hash1(seed * 17.31 + 1.13)),
        mix(0.26, 0.66, hash1(seed * 31.73 + 4.71))
    );
    vec2 impact = vec2(impactUV.x * aspect, impactUV.y);

    float baseT = max(0.0, reveal - 0.25);
    vec2 estOrig = pos - vec2(0.0, GRAVITY * baseT * baseT);
    vec2 centerCell = floor(toWarped(estOrig, impact) * GRID_SCALE);

    float crackProg = clamp(reveal / 0.22, 0.0, 1.0);
    float crackRadius = pow(crackProg, 1.15) * (aspect * 0.95 + 0.25);

    bool hit = false;
    float bestZ = -1e5;
    vec2 bestUV = uv;
    float bestEdgePx = 1e5;
    float bestTilt = 0.0;
    float bestT = 0.0;
    float bestDistImpact = 0.0;
    vec2 bestLocalPos = vec2(0.0);
    vec2 bestTiltAxis = vec2(1.0, 0.0);

    float shadowAccum = 0.0;
    float endFade = 1.0 - smoothstep(0.92, 0.995, reveal);

    for (int cy = -2; cy <= 2; cy++) {
        for (int cx = -2; cx <= 2; cx++) {
            vec2 cell = centerCell + vec2(float(cx), float(cy));
            vec2 siteW = cellSiteW(cell, seed);
            vec2 cPos = fromWarped(siteW / GRID_SCALE, impact);

            float distImp = length(cPos - impact);
            vec2 hA = hash22(cell + vec2(seed * 53.1 + 7.2, seed * 29.3 + 11.4));
            vec2 hB = hash22(cell + vec2(seed * 91.7 + 3.9, seed * 67.1 + 21.8));
            float hC = hash21(cell + vec2(seed * 43.9 + 15.1, seed * 71.3 + 5.7));

            float releaseT = 0.17 + 0.13 * clamp(distImp / 1.15, 0.0, 1.0) + 0.045 * hA.x;
            float t = max(0.0, reveal - releaseT);

            vec2 dirOut = distImp > 1e-4 ? (cPos - impact) / distImp : vec2(0.0, -1.0);
            vec2 burstVel = dirOut * (0.14 + 0.12 * hA.y) * exp(-distImp * 0.65);
            vec2 driftVel = vec2((hB.x - 0.5) * 0.24, -0.10 * hB.y);
            vec2 disp = (burstVel + driftVel) * t + vec2(0.0, GRAVITY * t * t);

            float scale = max(0.75, 1.0 - 0.14 * t);
            float rot = (hB.y - 0.5) * 2.4 * t;
            float tiltAngle = (0.75 + 1.15 * hC) * t;
            float cosTilt = max(0.28, cos(min(tiltAngle, 1.28)));
            float axisA = hA.x * TAU;
            vec2 tiltAxis = vec2(cos(axisA), sin(axisA));

            vec2 q = invertShard(pos, cPos, disp, scale, rot, tiltAxis, cosTilt);
            vec2 wq = toWarped(q, impact) * GRID_SCALE;
            vec2 dq = wq - siteW;

            if (dot(dq, dq) <= 1.45 && q.x >= -px && q.x <= aspect + px && q.y >= -px && q.y <= 1.0 + px) {
                float edW = cellVoronoiEdge(wq, cell, siteW, seed);
                if (edW >= 0.0) {
                    float z = hC * 0.5 - 0.25 * t;
                    if (!hit || z > bestZ) {
                        float r = length(q - impact);
                        float localScale = (1.0 + WARP_K * r) / GRID_SCALE;
                        float screenEdge = edW * localScale;
                        float rectEdge = min(min(q.x, aspect - q.x), min(q.y, 1.0 - q.y));
                        hit = true;
                        bestZ = z;
                        bestUV = vec2(q.x / aspect, q.y);
                        bestEdgePx = min(screenEdge, rectEdge);
                        bestTilt = sin(min(tiltAngle, 1.28));
                        bestT = t;
                        bestDistImpact = distImp;
                        bestLocalPos = q - cPos;
                        bestTiltAxis = tiltAxis;
                    }
                }
            }

            if (t > 0.002) {
                float sLift = smoothstep(0.0, 0.16, t);
                vec2 shOff = vec2(0.015, 0.032) * sLift;
                vec2 sq = invertShard(pos - shOff, cPos, disp, scale, rot, tiltAxis, cosTilt);
                if (sq.x >= -0.02 && sq.x <= aspect + 0.02 && sq.y >= -0.02 && sq.y <= 1.02) {
                    vec2 wsq = toWarped(sq, impact) * GRID_SCALE;
                    vec2 dsq = wsq - siteW;
                    if (dot(dsq, dsq) <= 1.55) {
                        float sedW = cellVoronoiEdge(wsq, cell, siteW, seed);
                        float r = length(sq - impact);
                        float localScale = (1.0 + WARP_K * r) / GRID_SCALE;
                        float sEdge = min(sedW * localScale, min(min(sq.x, aspect - sq.x), min(sq.y, 1.0 - sq.y)));
                        float shSoft = smoothstep(-0.020 * sLift - px, 0.009 * sLift + px, sEdge);
                        shadowAccum = max(shadowAccum, shSoft * 0.44 * sLift * (1.0 - smoothstep(0.45, 0.85, t)));
                    }
                }
            }
        }
    }

    vec4 accum = vec4(0.0);
    float shAlpha = shadowAccum * endFade;
    if (shAlpha > 0.001) {
        accum = vec4(shadowColor.rgb * shAlpha, shAlpha);
    }

    if (hit) {
        vec4 shot = texture(source, clamp(bestUV, 0.0, 1.0));
        float detached = smoothstep(0.0, 0.025, bestT);
        float edgeAA = mix(1.0, smoothstep(0.0, max(1.5 * px, 0.0012), bestEdgePx), detached);

        float tiltShade = 1.0 - 0.18 * bestTilt;
        float specBand = dot(bestLocalPos, vec2(-bestTiltAxis.y, bestTiltAxis.x));
        float sheen = exp(-abs(specBand) * 14.0) * bestTilt * 0.18;
        shot.rgb = shot.rgb * tiltShade + mix(rimColor.rgb, vec3(1.0), 0.5) * sheen * shot.a;

        float angleToImp = atan(pos.y - impact.y, pos.x - impact.x);
        float jaggedR = crackRadius * (0.88 + 0.12 * sin(angleToImp * 7.0 + seed * 19.0) * cos(angleToImp * 3.0 - seed * 11.0));
        float curDist = length(pos - impact);
        float crackVis = smoothstep(jaggedR + 0.05, jaggedR - 0.06, curDist) * smoothstep(0.0, 0.03, reveal);

        float crackW = max(2.2 * px, 0.0032);
        float crackLine = (1.0 - smoothstep(0.0, crackW, bestEdgePx)) * crackVis * (1.0 - smoothstep(0.0, 0.05, bestT));
        float crackDark = (1.0 - smoothstep(0.0, crackW * 2.0, bestEdgePx)) * crackVis * (1.0 - smoothstep(0.0, 0.05, bestT));
        shot.rgb = mix(shot.rgb, shadowColor.rgb * shot.a, crackDark * 0.65);
        shot.rgb = mix(shot.rgb, mix(crackColor.rgb, vec3(1.0), 0.6) * shot.a, crackLine * 0.9);

        if (bestT <= 0.001 && curDist < 0.24) {
            float rayAng = fract((angleToImp / TAU) * 7.0 + seed * 3.13);
            float rayD = min(rayAng, 1.0 - rayAng) * curDist;
            float starCrack = (1.0 - smoothstep(0.0, max(1.4 * px, 0.0018), rayD)) * (1.0 - smoothstep(0.04, 0.24, curDist)) * crackVis;
            shot.rgb = mix(shot.rgb, mix(crackColor.rgb, vec3(1.0), 0.6) * shot.a, starCrack * 0.72);
        }

        float rimW = max(2.6 * px, 0.0046);
        float falling = smoothstep(0.0, 0.06, bestT);
        float rimStrength = (1.0 - smoothstep(0.0, rimW, bestEdgePx)) * falling * (0.35 + 0.65 * bestTilt);
        vec3 rimCol = mix(rimColor.rgb, vec3(1.0), 0.6);
        shot.rgb = mix(shot.rgb, rimCol * shot.a, clamp(rimStrength, 0.0, 0.96));

        float flash = exp(-curDist * 10.0) * smoothstep(0.0, 0.025, reveal) * (1.0 - smoothstep(0.03, 0.16, reveal));
        shot.rgb = mix(shot.rgb, vec3(1.0) * shot.a, flash * 0.45);

        vec4 shardCol = shot * (edgeAA * endFade);
        accum = shardCol + accum * (1.0 - shardCol.a);
    }

    fragColor = accum * qt_Opacity;
}
