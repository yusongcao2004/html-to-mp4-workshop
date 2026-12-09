'use strict';

const tau = 2 * Math.PI;
const ink = '#253b42';
const orange = '#bf4930';
const teal = '#48756b';

function point(t) {
  return [320 + 235 * Math.sin(tau * t), 178 + 72 * Math.sin(2 * tau * t)];
}

function trace(ctx, start, end, color, width) {
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.beginPath();
  ctx.moveTo(...point(start));
  for (let i = 1; i <= 160; i++) {
    ctx.lineTo(...point(start + (end - start) * i / 160));
  }
  ctx.stroke();
}

function drawOrbit(ctx, seconds) {
  if (!Number.isFinite(seconds)) throw new TypeError('Expected seconds as a finite number');
  const remainder = seconds % 10;
  const time = remainder < 0 ? remainder + 10 : remainder;
  const beat = Math.floor(time * 2);
  const phase = time / 10;
  const onBeat = time < beat / 2 + 0.12;
  const [x, y] = point(phase);

  ctx.fillStyle = '#e9e5d7';
  ctx.fillRect(0, 0, 640, 360);
  ctx.fillStyle = ink;
  ctx.fillRect(38, 34, 36, 36);
  ctx.fillStyle = onBeat ? '#f6f6f6' : '#303030';
  ctx.fillRect(45, 41, 22, 22);
  ctx.fillStyle = ink;
  ctx.font = 'bold 25px sans-serif';
  ctx.fillText('Orbit study', 87, 60);
  ctx.font = '14px monospace';
  ctx.textAlign = 'right';
  ctx.fillText(time.toFixed(2) + ' s', 602, 57);
  ctx.textAlign = 'left';

  ctx.fillStyle = '#d7d4c7';
  for (let gx = 40; gx <= 600; gx += 20) {
    for (let gy = 98; gy <= 258; gy += 20) {
      ctx.fillRect(gx - 1, gy - 1, 2, 2);
    }
  }
  ctx.fillStyle = '#bec0b3';
  ctx.fillRect(40, 178, 561, 1);
  ctx.fillRect(320, 98, 1, 161);
  trace(ctx, 0, 1, '#a7b3a5', 2);
  trace(ctx, phase - 0.17, phase, teal, 5);
  ctx.fillStyle = ink;
  ctx.beginPath();
  ctx.arc(x, y, 10, 0, tau);
  ctx.fill();
  ctx.fillStyle = orange;
  ctx.beginPath();
  ctx.arc(x, y, 6, 0, tau);
  ctx.fill();

  ctx.fillStyle = ink;
  ctx.font = '13px monospace';
  ctx.fillText('BEAT ' + String(beat + 1).padStart(2, '0') + ' / 20', 40, 300);
  for (let i = 0; i < 20; i++) {
    ctx.fillStyle = i === beat ? orange : i < beat ? teal : '#c9cabc';
    ctx.fillRect(40 + i * 28, 311, 23, 8);
  }
}

if (typeof module !== 'undefined') module.exports = drawOrbit;
