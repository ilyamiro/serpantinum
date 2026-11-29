import React, {type CSSProperties} from 'react';
import {FESTIVE_COLORS} from '@site/src/festive';
import styles from './styles.module.css';

const SEGMENT_WIDTH = 84;
const SEGMENT_COUNT = 48;
const SAG = 12;
const BULB_T = [0.3, 0.7];
const BULB_COLORS = [FESTIVE_COLORS.red, FESTIVE_COLORS.gold, FESTIVE_COLORS.green, FESTIVE_COLORS.blue];

function wireY(t: number): number {
  return 1 + 2 * SAG * t * (1 - t);
}

export default function Garland(): React.JSX.Element {
  return (
    <div className={styles.garland} aria-hidden="true">
      <svg className={styles.defs} width={0} height={0}>
        <defs>
          {BULB_COLORS.map((color, i) => (
            <radialGradient key={color} id={`festive-halo-${i}`}>
              <stop offset="0%" stopColor={color} stopOpacity={0.9} />
              <stop offset="100%" stopColor={color} stopOpacity={0} />
            </radialGradient>
          ))}
        </defs>
      </svg>
      {Array.from({length: SEGMENT_COUNT}, (_, seg) => (
        <svg
          key={seg}
          className={styles.segment}
          width={SEGMENT_WIDTH}
          height={24}
          viewBox={`0 0 ${SEGMENT_WIDTH} 24`}>
          <path
            className={styles.wire}
            d={`M0,1 Q${SEGMENT_WIDTH / 2},${1 + SAG * 2} ${SEGMENT_WIDTH},1`}
          />
          {BULB_T.map((t, j) => {
            const k = seg * 2 + j;
            const x = SEGMENT_WIDTH * t;
            const y = wireY(t);
            const colorIndex = (k * 3) % BULB_COLORS.length;
            const color = BULB_COLORS[colorIndex];
            const style = {
              '--bulb': color,
              '--twinkle-delay': `${-((k * 37) % 29) * 0.11}s`,
              '--twinkle-duration': `${2.4 + ((k * 13) % 7) * 0.22}s`,
            } as CSSProperties;
            return (
              <g key={j} className={styles.bulb} style={style}>
                <circle
                  className={styles.halo}
                  cx={x}
                  cy={y + 5.6}
                  r={8}
                  fill={`url(#festive-halo-${colorIndex})`}
                />
                <rect className={styles.socket} x={x - 1.5} y={y - 0.5} width={3} height={2.6} rx={0.6} />
                <ellipse className={styles.glass} cx={x} cy={y + 5.6} rx={2.4} ry={3.4} />
                <ellipse className={styles.shine} cx={x - 0.8} cy={y + 4.6} rx={0.7} ry={1.2} />
              </g>
            );
          })}
        </svg>
      ))}
    </div>
  );
}
