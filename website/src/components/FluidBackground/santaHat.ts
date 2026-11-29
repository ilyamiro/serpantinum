import {FESTIVE_COLORS as C} from '@site/src/festive';

export const HAT_WIDTH = 46;
export const HAT_HEIGHT = 38;
export const HAT_ORIGIN_X = 28;
export const HAT_ORIGIN_Y = 19;

const SPRITE_SCALE = 3;

export function createSantaHatSprite(): HTMLCanvasElement | null {
  const sprite = document.createElement('canvas');
  sprite.width = HAT_WIDTH * SPRITE_SCALE;
  sprite.height = HAT_HEIGHT * SPRITE_SCALE;
  const ctx = sprite.getContext('2d');
  if (!ctx) return null;

  ctx.scale(SPRITE_SCALE, SPRITE_SCALE);
  ctx.translate(HAT_ORIGIN_X, HAT_ORIGIN_Y);

  ctx.fillStyle = 'rgba(0, 0, 0, 0.24)';
  ctx.beginPath();
  ctx.moveTo(4.0, -9.2);
  ctx.bezierCurveTo(-3.5, -9.6, -12.5, -2.2, -18.5, 6.8);
  ctx.bezierCurveTo(-11.0, 11.2, -1.0, 10.6, 5.2, 9.4);
  ctx.bezierCurveTo(9.8, 6.4, 9.8, -6.2, 4.0, -9.2);
  ctx.closePath();
  ctx.fill();

  const coneGrad = ctx.createLinearGradient(6, -9, -15, 9);
  coneGrad.addColorStop(0, C.redLight);
  coneGrad.addColorStop(0.55, C.red);
  coneGrad.addColorStop(1, C.redDark);

  ctx.beginPath();
  ctx.moveTo(5.6, -8.8);
  ctx.bezierCurveTo(-2.5, -9.2, -11.5, -2.5, -17.6, 6.2);
  ctx.bezierCurveTo(-9.4, 10.2, -0.6, 9.6, 5.6, 8.8);
  ctx.bezierCurveTo(8.2, 4.5, 8.2, -4.5, 5.6, -8.8);
  ctx.closePath();
  ctx.fillStyle = coneGrad;
  ctx.fill();
  ctx.strokeStyle = C.redEdge;
  ctx.lineWidth = 0.65;
  ctx.stroke();

  ctx.beginPath();
  ctx.moveTo(3.8, -5.2);
  ctx.bezierCurveTo(-2.2, -4.6, -8.8, -0.8, -14.2, 4.2);
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.25)';
  ctx.lineWidth = 1.25;
  ctx.lineCap = 'round';
  ctx.stroke();

  const puff = (px: number, py: number, rad: number) => {
    const g = ctx.createRadialGradient(px + rad * 0.22, py - rad * 0.28, rad * 0.1, px, py, rad);
    g.addColorStop(0, C.snow);
    g.addColorStop(1, C.snowShade);
    ctx.beginPath();
    ctx.arc(px, py, rad, 0, Math.PI * 2);
    ctx.fillStyle = g;
    ctx.fill();
    ctx.strokeStyle = 'rgba(0, 0, 0, 0.14)';
    ctx.lineWidth = 0.45;
    ctx.stroke();
  };

  const brim: [number, number, number][] = [
    [4.2, -8.6, 2.9],
    [6.0, -5.6, 3.2],
    [7.1, -2.0, 3.3],
    [7.1, 2.0, 3.3],
    [6.0, 5.6, 3.2],
    [4.2, 8.6, 2.9],
  ];
  for (const [px, py, rad] of brim) puff(px, py, rad);

  puff(-18.2, 6.6, 4.1);
  puff(-17.4, 5.6, 2.3);

  return sprite;
}
