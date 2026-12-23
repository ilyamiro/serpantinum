import React, {useEffect, useRef} from 'react';
import styles from './styles.module.css';

interface Flake {
  x: number;
  y: number;
  r: number;
  vy: number;
  sway: number;
  swayFreq: number;
  phase: number;
  alpha: number;
}

const SPRITE_RADIUS = 8;
const FADE_START = 0.72;
const AREA_PER_FLAKE = 15000;
const MIN_FLAKES = 16;
const MAX_FLAKES = 64;

function resetFlake(f: Flake, width: number, height: number, anywhere: boolean): Flake {
  const depth = Math.random();
  const r = 0.8 + depth * depth * 2.2;
  f.x = Math.random() * width;
  f.y = anywhere ? Math.random() * height : -r - Math.random() * 40;
  f.r = r;
  f.vy = 14 + depth * 26 + Math.random() * 6;
  f.sway = 6 + Math.random() * 14;
  f.swayFreq = 0.35 + Math.random() * 0.5;
  f.phase = Math.random() * Math.PI * 2;
  f.alpha = 0.35 + depth * 0.5;
  return f;
}

function makeFlake(width: number, height: number, anywhere: boolean): Flake {
  return resetFlake(
    {x: 0, y: 0, r: 1, vy: 14, sway: 6, swayFreq: 0.35, phase: 0, alpha: 0.5},
    width,
    height,
    anywhere,
  );
}

export default function Snowfall(): React.JSX.Element {
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const ctx = canvas.getContext('2d', {alpha: true});
    if (!ctx) return;

    let width = 0;
    let height = 0;
    const flakes: Flake[] = [];
    let rafId = 0;
    let lastNow = 0;
    let time = 0;
    let inView = true;
    let fadeY = 0;
    let fadeInv = 1;
    let isDark = document.documentElement.getAttribute('data-theme') === 'dark';

    const makeSprite = (color: string) => {
      const sprite = document.createElement('canvas');
      sprite.width = SPRITE_RADIUS * 2;
      sprite.height = SPRITE_RADIUS * 2;
      const sctx = sprite.getContext('2d');
      if (sctx) {
        sctx.fillStyle = color;
        sctx.beginPath();
        sctx.arc(SPRITE_RADIUS, SPRITE_RADIUS, SPRITE_RADIUS, 0, Math.PI * 2);
        sctx.fill();
      }
      return sprite;
    };
    const darkSprite = makeSprite('#ffffff');
    const lightSprite = makeSprite('#9fb2cf');

    const applySize = (nextW: number, nextH: number) => {
      if (nextW === width && nextH === height) return;
      width = nextW;
      height = nextH;
      canvas.width = Math.max(1, Math.round(width));
      canvas.height = Math.max(1, Math.round(height));
      fadeY = height * FADE_START;
      fadeInv = 1 / Math.max(1, height - fadeY);
      const count = Math.max(
        MIN_FLAKES,
        Math.min(MAX_FLAKES, Math.round((width * height) / AREA_PER_FLAKE)),
      );
      while (flakes.length < count) flakes.push(makeFlake(width, height, true));
      if (flakes.length > count) flakes.length = count;
    };

    const resize = () => {
      const rect = canvas.getBoundingClientRect();
      applySize(rect.width, rect.height);
    };

    const render = (now: number) => {
      rafId = 0;
      const dt = Math.min(0.05, Math.max(0, (now - lastNow) / 1000));
      lastNow = now;
      time += dt;

      const wind = Math.sin(time * 0.13) * 7;
      const sprite = isDark ? darkSprite : lightSprite;
      const alphaScale = isDark ? 1 : 0.85;
      ctx.clearRect(0, 0, width, height);

      for (let i = 0; i < flakes.length; i++) {
        const f = flakes[i];
        f.y += f.vy * dt;
        f.x += wind * dt * (0.5 + f.r * 0.3);
        if (f.y - f.r > height) {
          resetFlake(f, width, height, false);
          continue;
        }
        if (f.x < -20) f.x += width + 40;
        else if (f.x > width + 20) f.x -= width + 40;

        const x = f.x + Math.sin(time * f.swayFreq + f.phase) * f.sway;
        const fade = f.y > fadeY ? Math.max(0, 1 - (f.y - fadeY) * fadeInv) : 1;
        if (fade <= 0) continue;
        ctx.globalAlpha = f.alpha * alphaScale * fade;
        ctx.drawImage(sprite, x - f.r, f.y - f.r, f.r * 2, f.r * 2);
      }
      ctx.globalAlpha = 1;

      schedule();
    };

    const schedule = () => {
      if (rafId !== 0 || document.hidden || !inView) return;
      rafId = requestAnimationFrame(render);
    };

    const start = () => {
      if (rafId !== 0) return;
      lastNow = performance.now();
      schedule();
    };

    const stop = () => {
      if (rafId !== 0) {
        cancelAnimationFrame(rafId);
        rafId = 0;
      }
    };

    const handleVisibility = () => {
      if (document.hidden) stop();
      else start();
    };

    const themeObserver = new MutationObserver(() => {
      isDark = document.documentElement.getAttribute('data-theme') === 'dark';
    });
    themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['data-theme'],
    });

    const intersection =
      typeof IntersectionObserver !== 'undefined'
        ? new IntersectionObserver(([entry]) => {
            inView = entry.isIntersecting;
            if (inView) start();
            else stop();
          })
        : null;
    intersection?.observe(canvas);

    const resizeObserver =
      typeof ResizeObserver !== 'undefined'
        ? new ResizeObserver(([entry]) => {
            if (entry?.contentRect) {
              applySize(entry.contentRect.width, entry.contentRect.height);
            } else {
              resize();
            }
          })
        : null;
    resizeObserver?.observe(canvas);

    resize();
    document.addEventListener('visibilitychange', handleVisibility);
    start();

    return () => {
      stop();
      themeObserver.disconnect();
      intersection?.disconnect();
      resizeObserver?.disconnect();
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, []);

  return <canvas ref={canvasRef} className={styles.snowCanvas} aria-hidden="true" />;
}
