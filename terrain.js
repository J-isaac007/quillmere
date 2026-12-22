// Render a paper wash and a signed coast from a reproducible sequence of land edits.
const resolution = 2,
  width = W * resolution,
  height = H * resolution;
function surface(w = width, h = height) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  c.getContext('2d', { willReadFrequently: true });
  return c;
}

function paperNoise() {
  const rand = randomSource(93281);
  const field = new Float32Array(width * height);
  const grain = new Int8Array(field.length);
  for (let i = 0; i < field.length; i++) grain[i] = (rand() + rand() + rand() - 1.5) * 17;
  for (const [cell, amp] of [
    [480, 42],
    [240, 35],
    [110, 30],
    [56, 23],
    [27, 18],
    [12, 13],
    [6, 9],
    [3, 8],
  ]) {
    const stride = Math.ceil(width / cell) + 2;
    const grid = Float32Array.from({ length: stride * (Math.ceil(height / cell) + 2) }, () => rand() - 0.5);
    for (let y = 0; y < height; y++) {
      const top = Math.floor(y / cell) * stride,
        v = (y % cell) / cell;
      for (let x = 0; x < width; x++) {
        const k = top + Math.floor(x / cell),
          u = (x % cell) / cell;
        const a = grid[k] + (grid[k + 1] - grid[k]) * u,
          b = grid[k + stride] + (grid[k + stride + 1] - grid[k + stride]) * u;
        field[y * width + x] += (a + (b - a) * v) * amp;
      }
    }
  }
  return { field, grain };
}

function inkCoast(ctx, edit) {
  const { points: p, size, seed, erase } = edit,
    rand = randomSource(seed);
  function segment(x, y, u, v) {
    const dx = u - x,
      dy = v - y;
    if (dx * dx + dy * dy < 5) return ctx.lineTo(u, v);
    const roughness = (rand() - 0.5) * (dx * dx + dy * dy > 900 ? 0.52 : 0.82);
    const mx = (x + u) * 0.5 + dy * roughness,
      my = (y + v) * 0.5 - dx * roughness;
    segment(x, y, mx, my);
    segment(mx, my, u, v);
  }
  ctx.fillStyle = erase ? 'black' : 'white';
  ctx.beginPath();
  if (!size) {
    ctx.moveTo(p.at(-2), p.at(-1));
    for (let j = 0; j < p.length; j += 2) segment(p.at(j - 2), p.at(j - 1), p[j], p[j + 1]);
  } else {
    const r = size / 2;
    function dab(x, y) {
      const phase = rand() * 6.28;
      for (let i = 0; i <= 30; i++) {
        const a = (i * Math.PI) / 15;
        const d = r * (1 + Math.sin(a * 5 + phase) * 0.083 + rand() * 0.14);
        const u = x + Math.cos(a) * d,
          v = y + Math.sin(a) * d;
        if (i === 0) ctx.moveTo(u, v);
        else ctx.lineTo(u, v);
      }
      ctx.closePath();
    }
    dab(p[0], p[1]);
    for (let i = 2; i < p.length; i += 2) {
      const dx = p[i] - p[i - 2],
        dy = p[i + 1] - p[i - 1];
      const n = Math.ceil(Math.hypot(dx, dy) / (r * 0.45));
      for (let j = 1; j <= n; j++) dab(p[i - 2] + (dx * j) / n, p[i - 1] + (dy * j) / n);
    }
  }
  ctx.fill();
}

// Two chamfer passes approximate distance to the opposite side of the shore.
function shoreDistances(data) {
  const d = new Float32Array(width * height);
  d.fill(300);
  for (let i = 0; i < d.length; i++) {
    if (i % width && data[i * 4] > 127 !== data[i * 4 - 4] > 127) d[i] = d[i - 1] = 0;
    if (i >= width && data[i * 4] > 127 !== data[(i - width) * 4] > 127) d[i] = d[i - width] = 0;
  }
  for (const dir of [1, -1]) {
    for (let y = dir > 0 ? 1 : height - 2; y >= 0 && y < height; y += dir) {
      for (let x = dir > 0 ? 1 : width - 2; x > 0 && x < width - 1; x += dir) {
        const i = y * width + x,
          j = i - dir * width;
        d[i] = Math.min(d[i], d[i - dir] + 1, d[j] + 1, d[j - 1] + 1.414, d[j + 1] + 1.414);
      }
    }
  }
  return d;
}

const terrainCanvas = surface();
let paper;
function drawTerrain(doc) {
  paper ??= paperNoise();
  const ctx = terrainCanvas.getContext('2d', { willReadFrequently: true });
  ctx.save();
  ctx.fillStyle = 'black';
  ctx.fillRect(0, 0, width, height);
  ctx.scale(resolution, resolution);
  if (!doc.hidden.includes('land')) doc.terrain.forEach((edit) => inkCoast(ctx, edit));
  ctx.restore();
  const img = ctx.getImageData(0, 0, width, height),
    data = img.data;
  const distances = shoreDistances(data),
    { field, grain } = paper;
  for (let i = 0; i < distances.length; i++) {
    const k = i * 4,
      n = field[i],
      g = grain[i],
      d = distances[i] / resolution;
    const shore = Math.max(0, 1 - d / 52) ** 2;
    let r, b, h;
    if (data[k] > 127) {
      const meadow = Math.max(0, Math.min(1, (n + 5) / 36)) * (1 - shore);
      const shade = g + field[field.length - 1 - i] * 0.55 - shore * 27;
      r = 231 + shade - 68 * meadow;
      h = 211 + shade - 31 * meadow;
      b = 158 + shade - 45 * meadow;
      if (d <= 1.4) {
        r = 81 + g;
        h = 68 + g;
        b = 42 + g;
      } else if (d < 2.6) {
        r += 25;
        h += 23;
        b += 19;
      }
    } else {
      const chalk = Math.max(0, 1 - d / 10);
      const shade = n * 0.72 + g * 0.79;
      r = 102 + shade + 60 * shore + 58 * chalk;
      h = 159 + shade + 34 * shore + 29 * chalk;
      b = 170 + shade * 0.84 + 16 * shore + 19 * chalk;
      const contour = d + n * 0.025;
      if (d < 0.6) {
        r = 92 + g;
        h = 84 + g;
        b = 54 + g;
      } else if (
        Math.abs(contour - 5) < 0.62 ||
        Math.abs(contour - 10) < 0.48 ||
        Math.abs(contour - 16) < 0.33
      ) {
        r += 42;
        h += 38;
        b += 29;
      }
    }
    data[k] = r;
    data[k + 1] = h;
    data[k + 2] = b;
  }
  ctx.putImageData(img, 0, 0);
  ctx.save();
  ctx.scale(resolution, resolution);
  const rand = randomSource(891);
  // Short horizontal marks on the sea and sparse grass strokes inland.
  for (let j = 0; j < 3650; j++) {
    const x = rand() * W,
      y = rand() * H,
      i = Math.floor(y * resolution) * width + Math.floor(x * resolution);
    const land = data[i * 4] > data[i * 4 + 1];
    if (distances[i] < 42) continue;
    ctx.strokeStyle = land ? '#60491945' : j % 2 ? '#fffae352' : '#22495845';
    ctx.lineWidth = 0.85;
    ctx.beginPath();
    const len = rand() * 10 + 3;
    if (land) {
      ctx.moveTo(x - 2, y - 2);
      ctx.lineTo(x, y);
      ctx.lineTo(x + 0.5, y - 3);
      ctx.moveTo(x + 2, y);
      ctx.lineTo(x + 4, y - 1.5);
    } else {
      ctx.moveTo(x, y);
      ctx.quadraticCurveTo(x + len / 2, y - 1, x + len, y);
      if (j % 3 === 1) {
        ctx.moveTo(x + 4, y + 3);
        ctx.lineTo(x + len * 0.8 + 5, y + 3);
      }
    }
    ctx.stroke();
  }
  ctx.restore();
}
