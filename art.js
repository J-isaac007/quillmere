const sheet = new Image();
sheet.src = sheetURL;
const sprites = [];
// Source rectangles allow for irregular gutters in the original illustration.
const cells = [
  [0, 0, 310, 326],
  [313, 88, 312, 249],
  [690, 0, 212, 333],
  [947, 72, 307, 263],
  [0, 349, 311, 239],
  [313, 344, 312, 257],
  [626, 400, 318, 172],
  [945, 380, 309, 217],
  [0, 630, 312, 278],
  [360, 621, 219, 299],
  [622, 634, 315, 274],
  [939, 627, 315, 289],
  [4, 942, 307, 312],
  [318, 923, 301, 331],
  [624, 1050, 322, 182],
  [955, 925, 299, 329],
];
async function loadArtwork() {
  await Promise.all([
    sheet.decode(),
    document.fonts.load('20px Fell'),
    document.fonts.load('italic 20px Fell'),
    document.fonts.load('20px Cinzel'),
  ]);
  for (const [x, y, w, h] of cells) {
    const c = surface(w, h);
    c.getContext('2d').drawImage(sheet, x, y, w, h, 0, 0, w, h);
    sprites.push(c);
  }
}
function dimensions({ size, id }) {
  const { width: w, height: h } = sprites[id],
    s = size / Math.max(w, h);
  return [s * w, s * h];
}
function drawCompass(c) {
  c.save();
  c.translate(1197, 871);
  c.strokeStyle = c.fillStyle = '#263e42';
  const dark = '#273e40',
    light = '#f8e7bc';
  function circle(r, w) {
    c.beginPath();
    c.arc(0, 0, r, 0, Math.PI * 2);
    c.lineWidth = w;
    c.stroke();
  }
  circle(51, 0.95);
  circle(48, 1.5);
  circle(43, 0.7);
  circle(28, 1);
  for (let i = 0; i < 64; i++) {
    c.rotate(Math.PI / 32);
    c.beginPath();
    c.moveTo(0, 48);
    c.lineTo(0, i % 4 ? 44 : 41);
    c.stroke();
    if (i % 8 === 4) {
      c.beginPath();
      c.arc(0, 56, 1.7, 0, Math.PI * 2);
      c.fill();
    }
  }
  for (const [len, span, offset] of [
    [37, 6, Math.PI / 8],
    [55, 7, Math.PI / 4],
    [78, 11, 0],
  ]) {
    c.save();
    c.rotate(offset);
    const count = len === 37 ? 8 : 4;
    for (let i = 0; i < count; i++) {
      for (const s of [-1, 1]) {
        c.beginPath();
        c.moveTo(0, -len);
        c.lineTo(span * s, -span);
        c.lineTo(0, 0);
        c.closePath();
        c.fillStyle = s === 1 ? dark : light;
        c.fill();
        c.stroke();
      }
      c.rotate((2 * Math.PI) / count);
    }
    c.restore();
  }
  c.fillStyle = light;
  circle(8, 2);
  c.fill();
  c.fillStyle = dark;
  circle(4, 1);
  c.fill();
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.font = '18px Cinzel';
  c.fillText('N', 0, -90);
  c.fillText('S', 0, 93);
  c.fillText('W', -94, 1);
  c.fillText('E', 93, 1);
  c.restore();
}
function drawLine(c, { points: p, layer, style, size }) {
  c.save();
  c.lineCap = 'round';
  c.lineJoin = 'round';
  c.beginPath();
  c.moveTo(p[0], p[1]);
  for (let i = 2; i < p.length - 2; i += 2)
    c.quadraticCurveTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2);
  c.lineTo(p.at(-2), p.at(-1));
  if (layer === 'rivers') {
    c.lineWidth = size + 1.6;
    c.strokeStyle = '#527472';
    c.stroke();
    c.lineWidth = size;
    c.strokeStyle = '#81bac1';
    c.stroke();
  } else {
    c.lineWidth = size + 2;
    c.strokeStyle = '#fff1bd88';
    c.stroke();
    c.strokeStyle = style === 'trail' ? '#623b21' : '#974422';
    c.lineWidth = size;
    if (style !== 'solid') c.setLineDash(style === 'trail' ? [0.1, size * 2.4] : [size * 2.5, size * 2.1]);
    c.stroke();
  }
  c.restore();
}
function labelStyle(item) {
  const { layer, size, name, x, y, style } = item;
  const place = layer === 'symbols';
  const px = place ? (item.id === 0 ? 32 : 23) : size;
  const sea = style === 'sea',
    region = style === 'region' || (place && item.id === 0);
  return {
    x,
    y: place ? y + dimensions(item)[1] / 2 + px * 0.62 : y,
    px,
    text: region ? name.toUpperCase() : name,
    font: (['sea', 'italic'].includes(style) ? 'italic ' : '') + px + 'px ' + (region ? 'Cinzel' : 'Fell'),
    spacing: (sea || region ? px * 0.12 : 0) + 'px',
    color: sea ? '#203f50' : '#39291f',
    halo: sea ? '#bad6cd' : '#f5e4b7',
  };
}
function drawLabel(c, item) {
  const { x, y, px, text, font, spacing, color, halo } = labelStyle(item);
  c.save();
  c.translate(x, y);
  c.rotate(((item.angle || 0) * Math.PI) / 180);
  c.font = font;
  c.letterSpacing = spacing;
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.fillStyle = color;
  c.strokeStyle = halo;
  c.lineJoin = 'round';
  c.lineWidth = px * 0.15;
  c.shadowBlur = 7;
  c.shadowColor = halo;
  c.strokeText(text, 0, 0);
  c.fillText(text, 0, 0);
  c.shadowBlur = 0;
  c.fillText(text, 0, 0);
  c.restore();
}
function drawSymbol(c, item) {
  const [w, h] = dimensions(item);
  c.drawImage(sprites[item.id], item.x - w / 2, item.y - h / 2, w, h);
}
function renderMap(canvas, doc) {
  const c = canvas.getContext('2d');
  c.save();
  c.scale(canvas.width / W, canvas.height / H);
  c.imageSmoothingQuality = 'high';
  c.drawImage(terrainCanvas, 0, 0, W, H);
  const visible = doc.items.filter((it) => !doc.hidden.includes(it.layer));
  for (const layer of ['rivers', 'paths', 'symbols']) {
    for (const it of visible)
      if (it.layer === layer) {
        if (layer === 'symbols') drawSymbol(c, it);
        else drawLine(c, it);
      }
  }
  if (!doc.hidden.includes('labels')) {
    for (const item of visible) if (item.name) drawLabel(c, item);
  }
  if (doc.compass) drawCompass(c);
  c.restore();
}

function hitTest(c, doc, x, y, margin = 5) {
  const items = doc.items.filter((it) => !doc.hidden.includes(it.layer)).reverse();
  if (!doc.hidden.includes('labels')) {
    for (const item of items)
      if (item.name) {
        const l = labelStyle(item),
          a = (-(item.angle || 0) * Math.PI) / 180;
        const dx = x - l.x,
          dy = y - l.y;
        c.font = l.font;
        c.letterSpacing = l.spacing;
        if (
          Math.abs(dx * Math.cos(a) - dy * Math.sin(a)) <= c.measureText(l.text).width / 2 + margin &&
          Math.abs(dx * Math.sin(a) + dy * Math.cos(a)) <= l.px * 0.55 + margin
        )
          return item;
      }
  }
  for (const item of items) {
    if (item.layer !== 'symbols') continue;
    const [w, h] = dimensions(item);
    if (Math.abs(x - item.x) <= w / 2 + margin && Math.abs(y - item.y) <= h / 2 + margin) return item;
  }
  for (const { layer } of [{ layer: 'paths' }, { layer: 'rivers' }]) {
    for (const item of items)
      if (item.layer === layer) {
        const p = item.points;
        for (let i = 2; i < p.length; i += 2) {
          const u = x - p[i - 2],
            v = y - p[i - 1],
            dx = p[i] - p[i - 2],
            dy = p[i + 1] - p[i - 1];
          const t = Math.max(0, Math.min(1, (u * dx + v * dy) / (dx * dx + dy * dy || 1)));
          if (Math.hypot(u - t * dx, v - t * dy) < margin + item.size / 2) return item;
        }
      }
  }
}
