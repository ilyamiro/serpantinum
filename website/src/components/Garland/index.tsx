import React, {memo, useEffect, useMemo, useRef, useState, type CSSProperties} from 'react';
import {FESTIVE_COLORS} from '@site/src/festive';
import styles from './styles.module.css';

interface Point {
  x: number;
  y: number;
}

interface Swag {
  a: Point;
  b: Point;
  c: Point;
}

interface Layout {
  width: number;
  height: number;
  anchors: Point[];
  swags: Swag[];
  longest: number;
}

const BULB_COLORS = [FESTIVE_COLORS.red, FESTIVE_COLORS.gold, FESTIVE_COLORS.green, FESTIVE_COLORS.blue];
const BULB_SPACING = 38;
const ITEM_SELECTOR = '.navbar__inner .navbar__items > *';
const EXTRA_HEIGHT = 48;
const TWINKLE_GROUPS = [
  {duration: 2.4, delay: -0.4},
  {duration: 2.84, delay: -1.9},
  {duration: 3.28, delay: -0.9},
  {duration: 2.62, delay: -2.5},
  {duration: 3.06, delay: -1.4},
  {duration: 3.5, delay: -3.1},
];

interface Bulb {
  key: string;
  transform: string;
  colorIndex: number;
  group: number;
}

function quad(s: Swag, t: number): Point {
  const u = 1 - t;
  return {
    x: u * u * s.a.x + 2 * u * t * s.c.x + t * t * s.b.x,
    y: u * u * s.a.y + 2 * u * t * s.c.y + t * t * s.b.y,
  };
}

function quadAngle(s: Swag, t: number): number {
  const dx = 2 * (1 - t) * (s.c.x - s.a.x) + 2 * t * (s.b.x - s.c.x);
  const dy = 2 * (1 - t) * (s.c.y - s.a.y) + 2 * t * (s.b.y - s.c.y);
  return Math.atan2(dy, dx);
}

function measure(nav: HTMLElement): Layout | null {
  const navRect = nav.getBoundingClientRect();
  const anchors = Array.from(nav.querySelectorAll<HTMLElement>(ITEM_SELECTOR))
    .map((el) => el.getBoundingClientRect())
    .filter((r) => r.width > 0 && r.height > 0)
    .map((r) => ({x: r.left + r.width / 2 - navRect.left, y: r.bottom - navRect.top + 1}))
    .sort((p, q) => p.x - q.x);
  if (anchors.length < 2) return null;

  const swags: Swag[] = [];
  let longest = 0;
  for (let i = 0; i < anchors.length - 1; i++) {
    const a = anchors[i];
    const b = anchors[i + 1];
    const gap = b.x - a.x;
    const sag = 4 + Math.min(18, gap * 0.05);
    swags.push({a, b, c: {x: (a.x + b.x) / 2, y: Math.max(a.y, b.y) + sag * 2}});
    if (gap > swags[longest].b.x - swags[longest].a.x) longest = i;
  }
  return {width: navRect.width, height: navRect.height + EXTRA_HEIGHT, anchors, swags, longest};
}

function Holly({x, y, flip}: {x: number; y: number; flip: boolean}) {
  return (
    <g transform={`translate(${x} ${y}) scale(${flip ? -1.35 : 1.35} 1.35)`}>
      <path className={styles.leaf} d="M0,0 C-2,-2.5 -5,-3 -8,-1.6 C-7,-0.6 -7.4,0.8 -6.2,1.4 C-4.4,2.2 -2,1.6 0,0 Z" />
      <path className={styles.leaf} d="M0,0 C1.2,2.6 1,5.6 -1,8 C-1.6,6.8 -3,6.8 -3.2,5.6 C-3.6,3.6 -2,1.6 0,0 Z" />
      <circle className={styles.berry} cx={1.4} cy={-0.6} r={1.9} />
      <circle className={styles.berry} cx={-0.6} cy={1.6} r={1.7} />
    </g>
  );
}

function layoutKey(layout: Layout | null): string {
  if (!layout) return '';
  const parts = [Math.round(layout.width), Math.round(layout.height)];
  for (const p of layout.anchors) parts.push(Math.round(p.x * 2), Math.round(p.y * 2));
  return parts.join(',');
}

function buildBulbs(layout: Layout): Bulb[] {
  const bulbs: Bulb[] = [];
  let k = 0;
  layout.swags.forEach((s, i) => {
    const length = Math.hypot(s.b.x - s.a.x, s.c.y - s.a.y);
    const count = Math.floor(length / BULB_SPACING);
    const isLongest = i === layout.longest;
    for (let j = 0; j < count; j++) {
      const t = (j + 0.5) / count;
      if (isLongest && Math.abs(t - 0.5) < 0.6 / count) continue;
      const p = quad(s, t);
      const tilt = (k % 2 === 0 ? 1 : -1) * 10;
      const angle = (quadAngle(s, t) * 180) / Math.PI + tilt;
      bulbs.push({
        key: `${i}-${j}`,
        transform: `translate(${p.x.toFixed(2)} ${p.y.toFixed(2)}) rotate(${angle.toFixed(2)})`,
        colorIndex: (k * 3) % BULB_COLORS.length,
        group: k % TWINKLE_GROUPS.length,
      });
      k++;
    }
  });
  return bulbs;
}

const GLASS_PATH = 'M-2.3,2.3 C-3.4,5 -1.8,8.6 0,10 C1.8,8.6 3.4,5 2.3,2.3 Z';

function GarlandArt({layout}: {layout: Layout}): React.JSX.Element {
  const bulbs = buildBulbs(layout);
  const viewBox = `0 0 ${layout.width} ${layout.height}`;
  const longestSwag = layout.swags[layout.longest];
  const bauble = quad(longestSwag, 0.5);
  const last = layout.anchors.length - 1;

  return (
    <>
      <svg className={styles.svg} width={layout.width} height={layout.height} viewBox={viewBox}>
        <defs>
          {BULB_COLORS.map((color, i) => (
            <radialGradient key={color} id={`festive-halo-${i}`}>
              <stop offset="0%" stopColor={color} stopOpacity={0.9} />
              <stop offset="100%" stopColor={color} stopOpacity={0} />
            </radialGradient>
          ))}
          <radialGradient id="festive-bauble" cx="35%" cy="30%" r="75%">
            <stop offset="0%" stopColor="#fff3c4" />
            <stop offset="45%" stopColor={FESTIVE_COLORS.gold} />
            <stop offset="100%" stopColor="#a8761a" />
          </radialGradient>
        </defs>

        <path
          className={styles.wire}
          d={layout.swags
            .map((s) => `M${s.a.x},${s.a.y} Q${s.c.x},${s.c.y} ${s.b.x},${s.b.y}`)
            .join(' ')}
        />

        {bulbs.map((b) => (
          <g key={b.key} transform={b.transform}>
            <circle className={styles.haloBase} cx={0} cy={6} r={8.5} fill={`url(#festive-halo-${b.colorIndex})`} />
            <rect className={styles.socket} x={-1.6} y={-0.4} width={3.2} height={2.8} rx={0.6} />
            <path className={styles.glassBase} d={GLASS_PATH} fill={BULB_COLORS[b.colorIndex]} />
            <ellipse className={styles.shine} cx={-0.9} cy={4.6} rx={0.6} ry={1.4} />
          </g>
        ))}

        {layout.anchors.map((p, i) =>
          i === 0 || i === last || i === layout.longest || i === layout.longest + 1 ? (
            <Holly key={i} x={p.x} y={p.y} flip={i > layout.longest} />
          ) : (
            <circle key={i} className={styles.knot} cx={p.x} cy={p.y} r={1.8} />
          ),
        )}
      </svg>

      {TWINKLE_GROUPS.map((g, gi) => (
        <svg
          key={gi}
          className={`${styles.svg} ${styles.twinkle}`}
          style={{animationDuration: `${g.duration}s`, animationDelay: `${g.delay}s`} as CSSProperties}
          width={layout.width}
          height={layout.height}
          viewBox={viewBox}>
          {bulbs
            .filter((b) => b.group === gi)
            .map((b) => (
              <g key={b.key} transform={b.transform}>
                <circle className={styles.haloGlow} cx={0} cy={6} r={8.5} fill={`url(#festive-halo-${b.colorIndex})`} />
                <path d={GLASS_PATH} fill={BULB_COLORS[b.colorIndex]} />
                <ellipse className={styles.shine} cx={-0.9} cy={4.6} rx={0.6} ry={1.4} />
              </g>
            ))}
        </svg>
      ))}

      <svg
        className={styles.bauble}
        style={{left: bauble.x - 9, top: bauble.y}}
        width={18}
        height={34}
        viewBox="-9 0 18 34">
        <line className={styles.thread} x1={0} y1={0} x2={0} y2={15} />
        <rect className={styles.cap} x={-2.2} y={14} width={4.4} height={3.2} rx={0.8} />
        <circle cx={0} cy={24.5} r={7.5} fill="url(#festive-bauble)" />
        <path className={styles.baubleBand} d="M-7.2,23.5 Q0,27.5 7.2,23.5" />
      </svg>
    </>
  );
}

function Garland(): React.JSX.Element {
  const rootRef = useRef<HTMLDivElement>(null);
  const [layout, setLayout] = useState<Layout | null>(null);
  const keyRef = useRef('');

  useEffect(() => {
    const nav = rootRef.current?.parentElement;
    if (!nav) return;
    let frame = 0;
    const update = () => {
      if (frame !== 0) return;
      frame = requestAnimationFrame(() => {
        frame = 0;
        const next = measure(nav);
        const key = layoutKey(next);
        if (key === keyRef.current) return;
        keyRef.current = key;
        setLayout(next);
      });
    };

    const observer = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(update) : null;
    const observeItems = () => {
      observer?.disconnect();
      observer?.observe(nav);
      nav.querySelectorAll<HTMLElement>(ITEM_SELECTOR).forEach((el) => observer?.observe(el));
      update();
    };
    const mutations = new MutationObserver(observeItems);
    nav
      .querySelectorAll('.navbar__inner, .navbar__inner .navbar__items')
      .forEach((el) => mutations.observe(el, {childList: true}));

    observeItems();
    window.addEventListener('resize', update, {passive: true});
    document.fonts?.ready.then(update).catch(() => {});

    return () => {
      if (frame !== 0) cancelAnimationFrame(frame);
      observer?.disconnect();
      mutations.disconnect();
      window.removeEventListener('resize', update);
    };
  }, []);

  const art = useMemo(() => (layout ? <GarlandArt layout={layout} /> : null), [layout]);

  return (
    <div ref={rootRef} className={styles.garland} aria-hidden="true">
      {art}
    </div>
  );
}

export default memo(Garland);
