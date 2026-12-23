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
const float GRID_SCALE = 7.0;
const float WARP_K = 2.1;
const float GRAVITY = 3.55;
const float WIN_SHIFT = 1.0;
const int WIN_N = 3;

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

float cellVoronoiEdge(vec2 wq, vec2 cell, vec2 siteC, float s, float stopBelow) {
    float minEdge = 1e5;
    for (int ny = -1; ny <= 1; ny++) {
        for (int nx = -1; nx <= 1; nx++) {
            if (minEdge < stopBelow) break;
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

float releaseAt(float distImp) {
    return 0.17 + 0.13 * clamp(distImp / 1.15, 0.0, 1.0);
}

vec2 flowDisp(vec2 o, vec2 impact) {
    vec2 dv = o - impact;
    float d = length(dv);
    float t = max(0.0, reveal - releaseAt(d) - 0.01);
    vec2 dir = d > 1e-4 ? dv / d : vec2(0.0, -1.0);
    vec2 vel = dir * 0.20 * exp(-d * 0.65) - vec2(0.0, 0.025);
    return vel * t + vec2(0.0, GRAVITY * t * t);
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

    float crackProg = clamp(reveal / 0.22, 0.0, 1.0);
    float crackRadius = pow(crackProg, 1.15) * (aspect * 0.95 + 0.25);

    bool hit = false;
    float bestZ = -1e5;
    vec2 bestUV = uv;
    float bestEdgePx = 1e5;
    float bestTilt = 0.0;
    float bestT = 0.0;
    vec2 bestLocalPos = vec2(0.0);
    vec2 bestTiltAxis = vec2(1.0, 0.0);

    float shadowAccum = 0.0;
    float endFade = 1.0 - smoothstep(0.92, 0.995, reveal);

    if (reveal <= 0.17) {
        vec2 wPos = toWarped(pos, impact) * GRID_SCALE;
        vec2 baseCell = floor(wPos - WIN_SHIFT);
        float localScale = (1.0 + WARP_K * length(pos - impact)) / GRID_SCALE;
        float rectEdge = min(min(pos.x, aspect - pos.x), min(pos.y, 1.0 - pos.y));
        for (int cy = 0; cy < WIN_N; cy++) {
            for (int cx = 0; cx < WIN_N; cx++) {
                vec2 cell = baseCell + vec2(float(cx), float(cy));
                vec2 siteW = cellSiteW(cell, seed);
                vec2 dq = wPos - siteW;
                if (dot(dq, dq) > 1.45) continue;
                float z = hash21(cell + vec2(seed * 43.9 + 15.1, seed * 71.3 + 5.7)) * 0.5;
                if (hit && z <= bestZ) continue;
                float edW = cellVoronoiEdge(wPos, cell, siteW, seed, 0.0);
                if (edW >= 0.0) {
                    hit = true;
                    bestZ = z;
                    bestEdgePx = min(edW * localScale, rectEdge);
                }
            }
        }
    } else {
        vec2 origin = pos;
        for (int i = 0; i < 3; i++) {
            origin = pos - flowDisp(origin, impact);
        }
        vec2 baseCell = floor(toWarped(origin, impact) * GRID_SCALE - WIN_SHIFT);

        vec2 sites[25];
        for (int j = 0; j < 5; j++) {
            for (int i = 0; i < 5; i++) {
                sites[j * 5 + i] = cellSiteW(baseCell + vec2(float(i - 1), float(j - 1)), seed);
            }
        }

        for (int cy = 0; cy < WIN_N; cy++) {
            for (int cx = 0; cx < WIN_N; cx++) {
                vec2 cell = baseCell + vec2(float(cx), float(cy));
                vec2 siteW = sites[(cy + 1) * 5 + cx + 1];
                vec2 cPos = fromWarped(siteW / GRID_SCALE, impact);

                float distImp = length(cPos - impact);
                vec2 hA = hash22(cell + vec2(seed * 53.1 + 7.2, seed * 29.3 + 11.4));
                vec2 hB = hash22(cell + vec2(seed * 91.7 + 3.9, seed * 67.1 + 21.8));
                float hC = hash21(cell + vec2(seed * 43.9 + 15.1, seed * 71.3 + 5.7));

                float t = max(0.0, reveal - releaseAt(distImp) - 0.02 * hA.x);

                vec2 dirOut = distImp > 1e-4 ? (cPos - impact) / distImp : vec2(0.0, -1.0);
                vec2 burstVel = dirOut * (0.17 + 0.06 * hA.y) * exp(-distImp * 0.65);
                vec2 driftVel = vec2((hB.x - 0.5) * 0.12, -0.05 * hB.y);
                vec2 disp = (burstVel + driftVel) * t + vec2(0.0, GRAVITY * t * t);

                float sLift = smoothstep(0.0, 0.16, t);
                vec2 shOff = vec2(0.015, 0.032) * sLift;

                float scale = max(0.75, 1.0 - 0.14 * t);
                float rot = (hB.y - 0.5) * 2.4 * t;
                float tiltAngle = (0.75 + 1.15 * hC) * t;
                float cosTilt = max(0.28, cos(min(tiltAngle, 1.28)));
                float axisA = hA.x * TAU;
                vec2 tiltAxis = vec2(cos(axisA), sin(axisA));

                float z = hC * 0.5 - 0.25 * t;
                vec2 q = invertShard(pos, cPos, disp, scale, rot, tiltAxis, cosTilt);
                vec2 wq = toWarped(q, impact) * GRID_SCALE;
                vec2 dq = wq - siteW;
                bool tryHit = (!hit || z > bestZ) && dot(dq, dq) <= 1.45 && q.x >= -px && q.x <= aspect + px && q.y >= -px && q.y <= 1.0 + px;

                vec2 sq = invertShard(pos - shOff, cPos, disp, scale, rot, tiltAxis, cosTilt);
                vec2 wsq = toWarped(sq, impact) * GRID_SCALE;
                float rq = length(sq - impact);
                vec2 dsq = wsq - siteW;
                bool tryShadow = t > 0.002 && dot(dsq, dsq) <= 1.55 && sq.x >= -0.02 && sq.x <= aspect + 0.02 && sq.y >= -0.02 && sq.y <= 1.02;

                if (tryHit || tryShadow) {
                    vec2 edW = vec2(1e5);
                    for (int ny = 0; ny < 3; ny++) {
                        for (int nx = 0; nx < 3; nx++) {
                            if (nx == 1 && ny == 1) continue;
                            vec2 siteN = sites[(cy + ny) * 5 + cx + nx];
                            vec2 diff = siteN - siteW;
                            vec2 n = diff * inversesqrt(max(dot(diff, diff), 1e-10));
                            vec2 mid = 0.5 * (siteW + siteN);
                            edW = min(edW, vec2(dot(mid - wq, n), dot(mid - wsq, n)));
                        }
                    }
                    if (tryHit && edW.x >= 0.0) {
                        float r = length(q - impact);
                        float localScale = (1.0 + WARP_K * r) / GRID_SCALE;
                        float rectEdge = min(min(q.x, aspect - q.x), min(q.y, 1.0 - q.y));
                        hit = true;
                        bestZ = z;
                        bestUV = vec2(q.x / aspect, q.y);
                        bestEdgePx = min(edW.x * localScale, rectEdge);
                        bestTilt = sin(min(tiltAngle, 1.28));
                        bestT = t;
                        bestLocalPos = q - cPos;
                        bestTiltAxis = tiltAxis;
                    }
                    if (tryShadow) {
                        float localScale = (1.0 + WARP_K * rq) / GRID_SCALE;
                        float sEdge = min(edW.y * localScale, min(min(sq.x, aspect - sq.x), min(sq.y, 1.0 - sq.y)));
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
