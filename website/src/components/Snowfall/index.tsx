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

const MAX_DPR = 1.5;
const AREA_PER_FLAKE = 15000;
const MIN_FLAKES = 16;
const MAX_FLAKES = 64;

function makeFlake(width: number, height: number, anywhere: boolean): Flake {
  const depth = Math.random();
  const r = 0.8 + depth * depth * 2.2;
  return {
    x: Math.random() * width,
    y: anywhere ? Math.random() * height : -r - Math.random() * 40,
    r,
    vy: 14 + depth * 26 + Math.random() * 6,
    sway: 6 + Math.random() * 14,
    swayFreq: 0.35 + Math.random() * 0.5,
    phase: Math.random() * Math.PI * 2,
    alpha: 0.35 + depth * 0.5,
  };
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
    let flakes: Flake[] = [];
    let rafId = 0;
    let lastNow = 0;
    let time = 0;
    let inView = true;

    const resize = () => {
      const rect = canvas.getBoundingClientRect();
      width = rect.width;
      height = rect.height;
      const dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR);
      canvas.width = Math.max(1, Math.round(width * dpr));
      canvas.height = Math.max(1, Math.round(height * dpr));
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const count = Math.max(
        MIN_FLAKES,
        Math.min(MAX_FLAKES, Math.round((width * height) / AREA_PER_FLAKE)),
      );
      while (flakes.length < count) flakes.push(makeFlake(width, height, true));
      if (flakes.length > count) flakes = flakes.slice(0, count);
    };

    const render = (now: number) => {
      rafId = 0;
      const dt = Math.min(0.05, Math.max(0, (now - lastNow) / 1000));
      lastNow = now;
      time += dt;

      const wind = Math.sin(time * 0.13) * 7;
      const dark = document.documentElement.getAttribute('data-theme') === 'dark';
      ctx.clearRect(0, 0, width, height);
      ctx.fillStyle = dark ? '#ffffff' : '#9fb2cf';

      for (let i = 0; i < flakes.length; i++) {
        const f = flakes[i];
        f.y += f.vy * dt;
        f.x += wind * dt * (0.5 + f.r * 0.3);
        if (f.y - f.r > height) {
          flakes[i] = makeFlake(width, height, false);
          continue;
        }
        if (f.x < -20) f.x += width + 40;
        else if (f.x > width + 20) f.x -= width + 40;

        const x = f.x + Math.sin(time * f.swayFreq + f.phase) * f.sway;
        ctx.globalAlpha = dark ? f.alpha : f.alpha * 0.85;
        ctx.beginPath();
        ctx.arc(x, f.y, f.r, 0, Math.PI * 2);
        ctx.fill();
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
      typeof ResizeObserver !== 'undefined' ? new ResizeObserver(resize) : null;
    resizeObserver?.observe(canvas);

    resize();
    document.addEventListener('visibilitychange', handleVisibility);
    start();

    return () => {
      stop();
      intersection?.disconnect();
      resizeObserver?.disconnect();
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, []);

  return <canvas ref={canvasRef} className={styles.snowCanvas} aria-hidden="true" />;
}
