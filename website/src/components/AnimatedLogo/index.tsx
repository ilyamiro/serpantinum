import React, {useRef, useEffect} from 'react';
import useBaseUrl from '@docusaurus/useBaseUrl';
import {FESTIVE} from '@site/src/festive';
import styles from './styles.module.css';

const VS_SOURCE = `
attribute vec2 a_position;
varying vec2 v_texCoord;
void main() {
    v_texCoord = vec2((a_position.x + 1.0) * 0.5, (1.0 - a_position.y) * 0.5);
    gl_Position = vec4(a_position, 0.0, 1.0);
}
`;

const FS_SOURCE = `
precision highp float;
varying vec2 v_texCoord;
uniform vec2 u_itemSize;
uniform vec4 u_baseColor;
uniform vec4 u_bgColor;
uniform float u_prog[5];
uniform float u_fillY[5];
uniform float u_baseAmp[5];
uniform float u_localPhase[5];
uniform float u_filledDarken;
uniform sampler2D u_mask;

void main() {
    float maskAlpha = texture2D(u_mask, v_texCoord).a;
    if (maskAlpha <= 0.001) {
        gl_FragColor = vec4(0.0);
        return;
    }

    vec4 accum = u_filledDarken > 0.0
        ? vec4(u_baseColor.rgb / u_filledDarken, u_baseColor.a)
        : u_bgColor;

    if (u_prog[4] >= 1.0) {
        gl_FragColor = accum * maskAlpha;
        return;
    }

    vec2 p = v_texCoord * u_itemSize;
    float px1 = p.x * 0.015;
    float px2 = px1 * 2.0;
    float px3 = px1 * 3.0;

    float darken[5];
    darken[0] = 2.5; darken[1] = 2.0; darken[2] = 1.5; darken[3] = 1.1; darken[4] = 1.0;

    for (int k = 0; k < 5; ++k) {
        float prog = u_prog[k];
        if (prog <= 0.0 || prog >= 1.0) continue;

        vec4 col = vec4(u_baseColor.rgb / darken[k], u_baseColor.a);
        float baseAmp = u_baseAmp[k];
        float lp = u_localPhase[k];

        float waveHeight =
            sin(lp * 1.5 + px1) * baseAmp +
            sin(lp * 3.0 + px2) * (baseAmp * 0.7) +
            sin(lp * 4.5 + px3) * (baseAmp * 0.4);

        float surfaceY = u_fillY[k] + waveHeight * 0.6;
        float edge = clamp(0.5 - (surfaceY - p.y), 0.0, 1.0);

        accum = mix(accum, col, edge);
    }

    gl_FragColor = accum * maskAlpha;
}
`;

const WAVE_AMPS = [1.8, 1.5, 1.2, 0.9, 0.6];
const WAVE_OFFSETS = [0.0, 0.5, 1.0, 1.5, 2.0];
const WAVE_DARKEN = [2.5, 2.0, 1.5, 1.1, 1.0];

function createShader(gl: WebGLRenderingContext, type: number, source: string): WebGLShader | null {
  const shader = gl.createShader(type);
  if (!shader) return null;
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
    gl.deleteShader(shader);
    return null;
  }
  return shader;
}

function parseCssColor(value: string, fallback: [number, number, number, number]): [number, number, number, number] {
  const trimmed = value.trim();
  if (trimmed.startsWith('#')) {
    let hex = trimmed.slice(1);
    if (hex.length === 3) {
      hex = hex[0] + hex[0] + hex[1] + hex[1] + hex[2] + hex[2];
    }
    if (hex.length >= 6) {
      const r = parseInt(hex.slice(0, 2), 16);
      const g = parseInt(hex.slice(2, 4), 16);
      const b = parseInt(hex.slice(4, 6), 16);
      if (!Number.isNaN(r) && !Number.isNaN(g) && !Number.isNaN(b)) {
        return [r / 255, g / 255, b / 255, 1.0];
      }
    }
  }
  const rgbMatch = trimmed.match(/rgba?\((\d+)[,\s]+(\d+)[,\s]+(\d+)/);
  if (rgbMatch) {
    return [
      Number(rgbMatch[1]) / 255,
      Number(rgbMatch[2]) / 255,
      Number(rgbMatch[3]) / 255,
      1.0,
    ];
  }
  return fallback;
}

let preloadedImg: HTMLImageElement | null = null;

export default function AnimatedLogo(): React.JSX.Element {
  const containerRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const shadowCanvasRef = useRef<HTMLCanvasElement>(null);
  const logoUrl = useBaseUrl('/img/logo.svg');
  const decorationsUrl = useBaseUrl('/img/logo-festive.webp');
  const animStateRef = useRef({
    startTime: 0,
    animId: 0,
    restart: () => {},
  });

  useEffect(() => {
    const canvas = canvasRef.current;
    const container = containerRef.current;
    if (!canvas || !container) return;

    let destroyed = false;

    if (!preloadedImg && typeof window !== 'undefined') {
      preloadedImg = new Image();
      preloadedImg.src = logoUrl;
    }

    const img = preloadedImg || new Image();
    if (!img.src) {
      img.src = logoUrl;
    }

    const getColors = () => {
      const style = getComputedStyle(document.documentElement);
      const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
      const fallbackBase: [number, number, number, number] = isDark
        ? [216 / 255, 199 / 255, 112 / 255, 1.0]
        : [107 / 255, 94 / 255, 16 / 255, 1.0];
      const fallbackBg: [number, number, number, number] = isDark
        ? [232 / 255, 226 / 255, 212 / 255, 1.0]
        : [30 / 255, 28 / 255, 19 / 255, 1.0];
      return {
        base: parseCssColor(style.getPropertyValue('--ifm-color-primary'), fallbackBase),
        bg: parseCssColor(style.getPropertyValue('--ifm-font-color-base'), fallbackBg),
      };
    };

    const initialColors = getColors();
    let colors = {
      base: [...initialColors.base],
      bg: [...initialColors.bg],
    };
    let targetColors = {
      base: [...initialColors.base],
      bg: [...initialColors.bg],
    };
    let isVisible = true;
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let renderFrame: ((now: number) => void) | null = null;

    const scheduleFrame = () => {
      if (destroyed || !isVisible || document.hidden || !renderFrame) return;
      if (animStateRef.current.animId === 0) {
        animStateRef.current.animId = requestAnimationFrame(renderFrame);
      }
    };

    const stopFrame = () => {
      if (animStateRef.current.animId !== 0) {
        cancelAnimationFrame(animStateRef.current.animId);
        animStateRef.current.animId = 0;
      }
    };

    let colorSyncFrame = 0;
    let drawShadow: ((isDark: boolean) => void) | null = null;
    const observer = new MutationObserver(() => {
      if (colorSyncFrame !== 0) return;
      colorSyncFrame = requestAnimationFrame(() => {
        colorSyncFrame = 0;
        if (destroyed) return;
        targetColors = getColors();
        drawShadow?.(document.documentElement.getAttribute('data-theme') === 'dark');
        if (reducedMotion) {
          colors = {
            base: [...targetColors.base],
            bg: [...targetColors.bg],
          };
          if (renderFrame) {
            renderFrame(performance.now());
          }
        } else {
          scheduleFrame();
        }
      });
    });
    observer.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['data-theme', 'data-preview-theme'],
    });

    const visibilityObserver =
      typeof IntersectionObserver !== 'undefined'
        ? new IntersectionObserver(
            ([entry]) => {
              isVisible = entry.isIntersecting;
              if (isVisible) {
                scheduleFrame();
              } else {
                stopFrame();
              }
            },
            {threshold: 0},
          )
        : null;
    visibilityObserver?.observe(container);

    const handleVisibilityChange = () => {
      if (document.hidden) {
        stopFrame();
      } else {
        scheduleFrame();
      }
    };
    document.addEventListener('visibilitychange', handleVisibilityChange);

    let cleanupGl: (() => void) | null = null;
    let initFrameId = 0;

    const initRenderer = () => {
      if (destroyed) return;
      const rect = container.getBoundingClientRect();
      const cssWidth = rect.width || 378;
      const cssHeight = rect.height || 378;
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const width = Math.round(cssWidth * dpr);
      const height = Math.round(cssHeight * dpr);

      canvas.width = width;
      canvas.height = height;

      const offscreen = document.createElement('canvas');
      offscreen.width = width;
      offscreen.height = height;
      const offCtx = offscreen.getContext('2d');
      if (offCtx) {
        const logoTargetHeight = Math.round(height * 0.96);
        const logoTargetWidth = Math.round(logoTargetHeight * (FESTIVE ? 1 : 0.88));
        const padX = Math.round((width - logoTargetWidth) / 2);
        const padY = Math.round((height - logoTargetHeight) / 2);
        offCtx.drawImage(img, padX, padY, logoTargetWidth, logoTargetHeight);
      }

      const shadowCanvas = shadowCanvasRef.current;
      const SHADOW_PAD = 48;
      if (shadowCanvas) {
        const shadowScale = 0.5;
        const sw = Math.max(1, Math.round((cssWidth + SHADOW_PAD * 2) * shadowScale));
        const sh = Math.max(1, Math.round((cssHeight + SHADOW_PAD * 2) * shadowScale));
        shadowCanvas.width = sw;
        shadowCanvas.height = sh;
        const sctx = shadowCanvas.getContext('2d');
        if (sctx) {
          const padPx = SHADOW_PAD * shadowScale;
          const drawW = cssWidth * shadowScale;
          const drawH = cssHeight * shadowScale;
          drawShadow = (isDark: boolean) => {
            sctx.clearRect(0, 0, sw, sh);
            sctx.globalCompositeOperation = 'source-over';
            sctx.shadowOffsetX = 0;
            sctx.shadowOffsetY = (isDark ? 12 : 10) * shadowScale;
            sctx.shadowBlur = (isDark ? 26 : 22) * shadowScale;
            sctx.shadowColor = isDark ? 'rgba(0, 0, 0, 0.55)' : 'rgba(0, 0, 0, 0.16)';
            sctx.drawImage(offscreen, padPx, padPx, drawW, drawH);

            sctx.shadowOffsetY = (isDark ? 3 : 2) * shadowScale;
            sctx.shadowBlur = (isDark ? 8 : 6) * shadowScale;
            sctx.shadowColor = isDark ? 'rgba(0, 0, 0, 0.42)' : 'rgba(0, 0, 0, 0.1)';
            sctx.drawImage(offscreen, padPx, padPx, drawW, drawH);

            sctx.shadowColor = 'transparent';
            sctx.shadowBlur = 0;
            sctx.shadowOffsetY = 0;
            sctx.globalCompositeOperation = 'destination-out';
            sctx.drawImage(offscreen, padPx, padPx, drawW, drawH);
            sctx.globalCompositeOperation = 'source-over';
          };
          drawShadow(document.documentElement.getAttribute('data-theme') === 'dark');
        }
      }

      let gl = canvas.getContext('webgl', {alpha: true, premultipliedAlpha: false});
      let program: WebGLProgram | null = null;
      let maskTexture: WebGLTexture | null = null;
      let posBuffer: WebGLBuffer | null = null;

      let locItemSize: WebGLUniformLocation | null = null;
      let locBaseColor: WebGLUniformLocation | null = null;
      let locBgColor: WebGLUniformLocation | null = null;
      let locProg: WebGLUniformLocation | null = null;
      let locFillY: WebGLUniformLocation | null = null;
      let locBaseAmp: WebGLUniformLocation | null = null;
      let locLocalPhase: WebGLUniformLocation | null = null;
      let locFilledDarken: WebGLUniformLocation | null = null;
      let locMask: WebGLUniformLocation | null = null;

      if (gl) {
        const vs = createShader(gl, gl.VERTEX_SHADER, VS_SOURCE);
        const fs = createShader(gl, gl.FRAGMENT_SHADER, FS_SOURCE);
        if (vs && fs) {
          program = gl.createProgram();
          if (program) {
            gl.attachShader(program, vs);
            gl.attachShader(program, fs);
            gl.linkProgram(program);
            if (gl.getProgramParameter(program, gl.LINK_STATUS)) {
              gl.useProgram(program);
              posBuffer = gl.createBuffer();
              gl.bindBuffer(gl.ARRAY_BUFFER, posBuffer);
              gl.bufferData(
                gl.ARRAY_BUFFER,
                new Float32Array([-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1]),
                gl.STATIC_DRAW,
              );

              const aPos = gl.getAttribLocation(program, 'a_position');
              gl.enableVertexAttribArray(aPos);
              gl.vertexAttribPointer(aPos, 2, gl.FLOAT, false, 0, 0);

              maskTexture = gl.createTexture();
              gl.bindTexture(gl.TEXTURE_2D, maskTexture);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
              gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
              gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, offscreen);

              locItemSize = gl.getUniformLocation(program, 'u_itemSize');
              locBaseColor = gl.getUniformLocation(program, 'u_baseColor');
              locBgColor = gl.getUniformLocation(program, 'u_bgColor');
              locProg = gl.getUniformLocation(program, 'u_prog');
              locFillY = gl.getUniformLocation(program, 'u_fillY');
              locBaseAmp = gl.getUniformLocation(program, 'u_baseAmp');
              locLocalPhase = gl.getUniformLocation(program, 'u_localPhase');
              locFilledDarken = gl.getUniformLocation(program, 'u_filledDarken');
              locMask = gl.getUniformLocation(program, 'u_mask');

              gl.viewport(0, 0, width, height);
              gl.clearColor(0.0, 0.0, 0.0, 0.0);
              gl.uniform2f(locItemSize, width, height);
              gl.activeTexture(gl.TEXTURE0);
              gl.bindTexture(gl.TEXTURE_2D, maskTexture);
              gl.uniform1i(locMask, 0);
            } else {
              program = null;
              gl = null;
            }
          }
        } else {
          gl = null;
        }
      }

      if (gl) {
        const glRef = gl;
        const progRef = program;
        const texRef = maskTexture;
        const bufRef = posBuffer;
        cleanupGl = () => {
          if (texRef) glRef.deleteTexture(texRef);
          if (bufRef) glRef.deleteBuffer(bufRef);
          if (progRef) glRef.deleteProgram(progRef);
        };
      }

      const ctx2d = !gl ? canvas.getContext('2d') : null;
      const progArr = new Float32Array(5);
      const fillYArr = new Float32Array(5);
      const baseAmpArr = new Float32Array(5);
      const localPhaseArr = new Float32Array(5);
      const s16 = 12.0 * dpr;

      let startTimestamp = performance.now();
      const fillDuration = 6500;
      const phaseDuration = 4500;

      const restart = () => {
        startTimestamp = performance.now();
        scheduleFrame();
      };
      animStateRef.current.restart = restart;

      const render = (now: number) => {
        animStateRef.current.animId = 0;
        if (destroyed) return;
        const elapsed = reducedMotion ? fillDuration : now - startTimestamp;
        const fillT = Math.min(1.0, Math.max(0.0, elapsed / fillDuration));
        const easedFill = 1.0 - Math.pow(1.0 - fillT, 3.0);
        const fillLevel = easedFill * 1.15;
        const wavePhase = ((elapsed % phaseDuration) / phaseDuration) * Math.PI * 2.0;

        let colorsChanging = false;
        for (let i = 0; i < 3; i++) {
          const dBase = targetColors.base[i] - colors.base[i];
          if (Math.abs(dBase) > 0.001) {
            colors.base[i] += dBase * 0.1;
            colorsChanging = true;
          } else {
            colors.base[i] = targetColors.base[i];
          }
          const dBg = targetColors.bg[i] - colors.bg[i];
          if (Math.abs(dBg) > 0.001) {
            colors.bg[i] += dBg * 0.1;
            colorsChanging = true;
          } else {
            colors.bg[i] = targetColors.bg[i];
          }
        }

        if (gl && program) {
          let filledDarken = 0.0;
          for (let k = 0; k < 5; k++) {
            const p = Math.min(1.0, Math.max(0.0, (fillLevel - k * 0.15) * 1.25));
            progArr[k] = p;
            if (p >= 1.0) {
              filledDarken = WAVE_DARKEN[k];
              fillYArr[k] = 0.0;
              baseAmpArr[k] = 0.0;
              localPhaseArr[k] = 0.0;
            } else if (p > 0.0) {
              fillYArr[k] = height * (1.0 - p);
              baseAmpArr[k] = s16 * Math.sin(p * Math.PI) * WAVE_AMPS[k];
              localPhaseArr[k] = wavePhase + WAVE_OFFSETS[k];
            } else {
              fillYArr[k] = height;
              baseAmpArr[k] = 0.0;
              localPhaseArr[k] = 0.0;
            }
          }

          gl.clear(gl.COLOR_BUFFER_BIT);
          gl.uniform4fv(locBaseColor, colors.base);
          gl.uniform4fv(locBgColor, colors.bg);
          gl.uniform1fv(locProg, progArr);
          gl.uniform1fv(locFillY, fillYArr);
          gl.uniform1fv(locBaseAmp, baseAmpArr);
          gl.uniform1fv(locLocalPhase, localPhaseArr);
          gl.uniform1f(locFilledDarken, filledDarken);
          gl.drawArrays(gl.TRIANGLES, 0, 6);
        } else if (ctx2d) {
          ctx2d.clearRect(0, 0, width, height);
          ctx2d.fillStyle = `rgba(${Math.round(colors.bg[0] * 255)}, ${Math.round(colors.bg[1] * 255)}, ${Math.round(colors.bg[2] * 255)}, 1.0)`;
          ctx2d.fillRect(0, 0, width, height);

          if (fillLevel > 0.001) {
            for (let k = 0; k < 5; ++k) {
              const prog = Math.min(1.0, Math.max(0.0, (fillLevel - k * 0.15) * 1.25));
              if (prog <= 0.0) continue;

              const r = Math.round((colors.base[0] * 255) / WAVE_DARKEN[k]);
              const g = Math.round((colors.base[1] * 255) / WAVE_DARKEN[k]);
              const b = Math.round((colors.base[2] * 255) / WAVE_DARKEN[k]);
              const col = `rgba(${r}, ${g}, ${b}, 1.0)`;

              if (prog >= 1.0) {
                ctx2d.fillStyle = col;
                ctx2d.fillRect(0, 0, width, height);
                continue;
              }

              const fillY = height * (1.0 - prog);
              const baseAmp = s16 * Math.sin(prog * Math.PI) * WAVE_AMPS[k];
              const localPhase = wavePhase + WAVE_OFFSETS[k];

              ctx2d.beginPath();
              ctx2d.moveTo(0, height);
              for (let x = 0; x <= width; x += 3) {
                let waveHeight = 0.0;
                for (let w = 1; w <= 3; ++w) {
                  const freq = w * 1.5;
                  const amp = baseAmp * (1.0 - (w - 1) * 0.3);
                  waveHeight += Math.sin(localPhase * freq + x * 0.01 * freq) * amp;
                }
                const surfaceY = fillY + waveHeight * 0.6;
                ctx2d.lineTo(x, surfaceY);
              }
              ctx2d.lineTo(width, height);
              ctx2d.closePath();
              ctx2d.fillStyle = col;
              ctx2d.fill();
            }
          }

          ctx2d.globalCompositeOperation = 'destination-in';
          ctx2d.drawImage(offscreen, 0, 0);
          ctx2d.globalCompositeOperation = 'source-over';
        }

        if (!reducedMotion && isVisible && !document.hidden && (fillT < 1.0 || colorsChanging)) {
          animStateRef.current.animId = requestAnimationFrame(render);
        }
      };

      renderFrame = render;
      if (reducedMotion) {
        render(performance.now());
      } else {
        scheduleFrame();
      }
    };

    const scheduleInit = () => {
      if (destroyed) return;
      initFrameId = requestAnimationFrame(() => {
        initFrameId = 0;
        initRenderer();
      });
    };

    if (img.complete && img.naturalWidth > 0) {
      scheduleInit();
    } else {
      img.onload = () => {
        scheduleInit();
      };
    }

    return () => {
      destroyed = true;
      if (colorSyncFrame !== 0) cancelAnimationFrame(colorSyncFrame);
      if (initFrameId !== 0) cancelAnimationFrame(initFrameId);
      observer.disconnect();
      visibilityObserver?.disconnect();
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      stopFrame();
      cleanupGl?.();
    };
  }, [logoUrl]);

  return (
    <div
      ref={containerRef}
      className={styles.logoContainer}
      onClick={() => animStateRef.current.restart()}
      title="Serpantinum">
      <canvas ref={shadowCanvasRef} className={styles.shadowCanvas} aria-hidden="true" />
      <canvas ref={canvasRef} className={styles.canvas} width={378} height={378} />
      {FESTIVE && (
        <img
          src={decorationsUrl}
          className={styles.decorations}
          width={1024}
          height={1024}
          alt=""
          draggable={false}
        />
      )}
    </div>
  );
}
