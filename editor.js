const $ = (s) => document.querySelector(s);
const icon = (name) =>
  `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[name]}</svg>`;
for (const el of document.querySelectorAll('[data-icon]')) {
  el.innerHTML = icon(el.dataset.icon);
  if (el.title) el.setAttribute('aria-label', el.title);
}
const map = $('#map'),
  overlay = $('#overlay'),
  ctx = overlay.getContext('2d', { willReadFrequently: true }),
  view = $('#viewport'),
  panel = $('#panel');
map.getContext('2d', { willReadFrequently: true });
const tools = {
  Select: ['mouse-pointer-2', 'V'],
  Pan: ['hand', 'H'],
  Land: ['mountain-snow', 'L'],
  Rivers: ['waves', 'R'],
  Paths: ['route', 'P'],
  Symbols: ['castle', 'S'],
  Labels: ['type', 'T'],
  Eraser: ['eraser', 'E'],
};
const settings = { Symbols: 90, Land: 70, Rivers: 5, Paths: 3, Labels: 28, Eraser: 36 };
let doc,
  tool = 'Symbols',
  stampId = 0,
  category = 'All symbols',
  filter = '',
  mode = 'Single',
  landMode = 'Raise',
  pathStyle = 'road',
  labelType = 'plain',
  selected,
  gesture,
  space = false,
  showLayers = innerHeight > 775;
let zoom = 1,
  panX = 0,
  panY = 0,
  scale,
  toastTimer;
const past = [],
  future = [],
  storageKey = 'quillmere-draft-v1';
function toast(message) {
  clearTimeout(toastTimer);
  $('#toast').hidden = false;
  $('#toast').textContent = message;
  toastTimer = setTimeout(() => ($('#toast').hidden = true), 2600);
}
function saveDraft() {
  $('#name').textContent = doc.name;
  document.title = doc.name + ' · Quillmere';
  $('#undo').disabled = !past.length;
  $('#redo').disabled = !future.length;
  try {
    localStorage.setItem(storageKey, JSON.stringify(doc));
    $('#status').innerHTML = icon('check') + 'Saved locally';
  } catch {
    $('#status').textContent = 'Draft unsaved';
    toast('Local storage unavailable. Use Save to keep a project file.');
  }
}
function refresh(terrain = false) {
  if (terrain) drawTerrain(doc);
  renderMap(map, doc);
  preview();
}
function commit(before, terrain = false) {
  if (before === JSON.stringify(doc)) return;
  past.push(before);
  if (past.length > 60) past.shift();
  future.length = 0;
  refresh(terrain);
  saveDraft();
  layerPanel();
}
function edit(fn, terrain = false) {
  const before = JSON.stringify(doc);
  fn();
  commit(before, terrain);
}
function restore(from, to) {
  if (!from.length || gesture) return;
  to.push(JSON.stringify(doc));
  const old = doc;
  doc = JSON.parse(from.pop());
  selected = null;
  refresh(
    old.hidden.includes('land') !== doc.hidden.includes('land') ||
      JSON.stringify(old.terrain) !== JSON.stringify(doc.terrain),
  );
  saveDraft();
  inspector();
  layerPanel();
}
$('#undo').onclick = () => restore(past, future);
$('#redo').onclick = () => restore(future, past);

function setSidebar(open) {
  $('aside').hidden = !open;
  $('#show').hidden = open;
}
$('#hide').onclick = () => setSidebar(false);
$('#show').onclick = () => setSidebar(true);
function choose(next, item = null) {
  if (gesture) return;
  tool = next;
  selected = item;
  if (next !== 'Pan') setSidebar(true);
  for (const b of document.querySelectorAll('#tools button,#atlas')) {
    b.classList.toggle('active', b.dataset.tool === next);
    b.setAttribute('aria-pressed', b.dataset.tool === next);
  }
  map.style.cursor = next === 'Pan' ? 'grab' : ['Select', 'Atlas'].includes(next) ? 'default' : 'crosshair';
  inspector();
  preview();
}
for (const [name, [glyph, key]] of Object.entries(tools)) {
  if (name === 'Land' || name === 'Eraser') $('#tools').append(document.createElement('i'));
  const btn = document.createElement('button');
  btn.dataset.tool = name;
  btn.title = name + ' (' + key + ')';
  btn.innerHTML = icon(glyph) + name;
  btn.onclick = () => choose(name);
  $('#tools').append(btn);
}
$('#atlas').dataset.tool = 'Atlas';
$('#atlas').onclick = () => choose(tool === 'Atlas' ? 'Select' : 'Atlas');

function layerPanel() {
  $('#layers').innerHTML =
    `<button id="toggleLayers" aria-expanded="${showLayers}">${icon('layers')}Layers${icon(showLayers ? 'chevron-down' : 'chevron-up')}</button>`;
  $('#toggleLayers').onclick = () => {
    showLayers = !showLayers;
    layerPanel();
  };
  if (!showLayers) return;
  for (const [key, [glyph, title]] of Object.entries(layers)) {
    const off = doc.hidden.includes(key);
    const row = document.createElement('div');
    row.className = 'layer' + (off ? ' off' : '');
    row.innerHTML =
      icon(glyph) +
      title +
      `<button title="${off ? 'Show' : 'Hide'} ${title}">${icon(off ? 'eye-off' : 'eye')}</button>`;
    row.querySelector('button').onclick = () => {
      edit(() => {
        doc.hidden = off ? doc.hidden.filter((x) => x !== key) : [...doc.hidden, key];
      }, key === 'land');
      if (selected?.layer === key) {
        selected = null;
        inspector();
      }
    };
    $('#layers').append(row);
  }
}
function dropdown(values, active, onChange, label) {
  const el = document.createElement('div');
  el.className = 'select';
  el.innerHTML = '<select></select>' + icon('chevron-down');
  const select = el.firstChild;
  select.setAttribute('aria-label', label);
  for (const [value, title] of Object.entries(values)) select.add(new Option(title, value));
  select.value = active;
  select.onchange = () => onChange(select.value);
  panel.append(el);
}
function slider(title, value, min, max, onChange, unit = ' px', target = panel) {
  const el = document.createElement('label');
  el.className = 'range';
  el.innerHTML = `<span class="field">${title}<output></output></span><input type="range" aria-label="${title}" min="${min}" max="${max}" value="${value}">`;
  const input = el.lastChild;
  function update() {
    el.querySelector('output').value = input.value + unit;
    input.style.setProperty('--pct', ((input.value - min) / (max - min)) * 100 + '%');
  }
  input.oninput = () => {
    update();
    onChange(+input.value);
  };
  update();
  target.append(el);
  return input;
}
function toggle(options, active, onChange, target = panel) {
  const row = document.createElement('div');
  row.className = 'switch';
  for (const [label, glyph] of Object.entries(options)) {
    const btn = document.createElement('button');
    btn.innerHTML = icon(glyph) + label;
    btn.classList.toggle('active', active === label);
    btn.onclick = () => {
      for (const b of row.children) b.classList.toggle('active', b === btn);
      onChange(label);
    };
    row.append(btn);
  }
  target.append(row);
}
function searchBox(value, callback) {
  const el = document.createElement('div');
  el.className = 'search';
  el.innerHTML =
    icon('search') +
    `<input type="search" placeholder="Search ${tool === 'Atlas' ? 'places' : 'symbols'}…" aria-label="Search">`;
  el.lastChild.value = value;
  el.lastChild.oninput = (e) => callback(e.target.value);
  panel.append(el);
}
function thumbnail(id) {
  const img = surface(148, 148),
    c = img.getContext('2d');
  c.imageSmoothingQuality = 'high';
  drawSymbol(c, { id, x: 74, y: 74, size: 144 });
  return img;
}
function symbolPanel() {
  function list() {
    const grid = $('#library');
    grid.replaceChildren();
    for (const id of categories[category]) {
      if (!symbols[id].toLowerCase().includes(filter.toLowerCase())) continue;
      const btn = document.createElement('button');
      btn.className = 'tile' + (id === stampId ? ' active' : '');
      btn.title = symbols[id];
      btn.ariaLabel = symbols[id];
      btn.append(thumbnail(id));
      btn.onclick = () => {
        stampId = id;
        grid.querySelector('.active')?.classList.remove('active');
        btn.classList.add('active');
      };
      grid.append(btn);
    }
    if (!grid.children.length) grid.innerHTML = '<p>No matching symbols.</p>';
  }
  searchBox(filter, (v) => {
    filter = v;
    list();
  });
  dropdown(
    Object.fromEntries(Object.keys(categories).map((k) => [k, k])),
    category,
    (v) => {
      category = v;
      list();
    },
    'Symbol category',
  );
  panel.insertAdjacentHTML('beforeend', '<div id="library"></div><div class="controls"></div>');
  list();
  const controls = $('.controls');
  slider('Symbol size', settings.Symbols, 12, 220, (v) => (settings.Symbols = v), ' px', controls);
  toggle({ Single: 'map-pin', Brush: 'paintbrush' }, mode, (v) => (mode = v), controls);
}
function paragraph(text) {
  const p = document.createElement('p');
  p.textContent = text;
  panel.append(p);
}
function atlasPanel() {
  const named = doc.items.filter((it) => it.name).sort((a, b) => a.name.localeCompare(b.name));
  function list(query) {
    const entries = $('#entries');
    entries.replaceChildren();
    for (const item of named) {
      if (!(item.name + ' ' + item.note).toLowerCase().includes(query.toLowerCase())) continue;
      const btn = document.createElement('button');
      btn.className = 'entry';
      btn.innerHTML = '<span></span>' + icon('locate-fixed');
      btn.firstChild.textContent = item.name;
      if (item.note) {
        const note = document.createElement('small');
        note.textContent = item.note;
        btn.firstChild.append(note);
      }
      if (item.id != null) btn.prepend(thumbnail(item.id));
      btn.onclick = () => {
        if (doc.hidden.includes(item.layer) || doc.hidden.includes('labels')) {
          edit(() => (doc.hidden = doc.hidden.filter((k) => k !== item.layer && k !== 'labels')));
        }
        zoom = Math.max(1.55, zoom);
        position();
        panX = (W / 2 - item.x) * scale;
        panY = (H / 2 - item.y) * scale;
        position();
        choose('Select', item);
      };
      entries.append(btn);
    }
    if (!entries.children.length) entries.innerHTML = '<p>No matching places.</p>';
  }
  if (!named.length) return paragraph('Name a symbol with Select or add a label to create your first entry.');
  searchBox('', list);
  panel.insertAdjacentHTML('beforeend', '<div class="stack" id="entries"></div>');
  list('');
}
const labelOptions = { plain: 'Place name', region: 'Region', italic: 'Italic', sea: 'Sea' };
const pathOptions = { road: 'Dashed road', trail: 'Dotted trail', solid: 'Solid line' };
function selectionPanel() {
  const item = selected;
  if (!item) {
    paragraph('Click a symbol, label, river or path to edit it. Drag it to move it across the map.');
    paragraph('Give a symbol a name to add it to your atlas. Notes stay private when you export an image.');
    toggle({ Compass: 'compass', None: 'x' }, doc.compass ? 'Compass' : 'None', (v) =>
      edit(() => (doc.compass = v === 'Compass')),
    );
    return;
  }
  const heading = document.createElement('h3');
  heading.textContent = symbols[item.id] || layers[item.layer][1];
  panel.append(heading);
  if (!item.points) {
    for (const [field, title, tag, max] of [
      ['name', 'Name', 'input', 60],
      ['note', 'Atlas notes', 'textarea', 4000],
    ]) {
      const label = document.createElement('label');
      label.textContent = title;
      const input = document.createElement(tag);
      input.value = item[field] || '';
      input.maxLength = max;
      input.placeholder = field === 'name' ? 'Name this place' : 'History, rumors, characters…';
      // Persist in-progress notes, but make the complete field edit one undo step.
      let before;
      input.oninput = () => {
        const value = field === 'name' ? input.value.trim() : input.value;
        if (field === 'name' && !value && item.layer === 'labels') return;
        before ??= JSON.stringify(doc);
        item[field] = value;
        saveDraft();
        if (field === 'name') refresh();
      };
      input.onblur = () => {
        input.value = item[field];
        if (before) commit(before);
        before = null;
      };
      label.append(input);
      panel.append(label);
    }
  }
  if (item.layer === 'labels' || item.layer === 'paths')
    dropdown(
      item.layer === 'labels' ? labelOptions : pathOptions,
      item.style,
      (v) => edit(() => (item.style = v)),
      'Style',
    );
  function adjust(title, key, min, max, unit) {
    let start;
    slider(
      title,
      item[key] || 0,
      min,
      max,
      (v) => {
        start ??= JSON.stringify(doc);
        item[key] = v;
        refresh();
      },
      unit,
    ).onchange = () => {
      if (start) commit(start);
      start = null;
    };
  }
  adjust(
    item.points ? 'Width' : 'Size',
    'size',
    item.points ? 1 : 8,
    item.points ? 20 : item.id != null ? 300 : 100,
    ' px',
  );
  if (item.layer === 'labels') adjust('Rotation', 'angle', -180, 180, '°');
  panel.insertAdjacentHTML(
    'beforeend',
    `<button id="delete" class="danger secondary">${icon('trash-2')}Delete</button>`,
  );
  $('#delete').onclick = removeSelection;
}
function removeSelection() {
  if (!selected) return;
  edit(() => {
    doc.items.splice(doc.items.indexOf(selected), 1);
    selected = null;
  });
  inspector();
}
function inspector() {
  $('#title').textContent = tool;
  panel.replaceChildren();
  switch (tool) {
    case 'Symbols':
      return symbolPanel();
    case 'Atlas':
      return atlasPanel();
    case 'Select':
      return selectionPanel();
    case 'Pan':
      return paragraph('Drag to move the map. Scroll to zoom. Hold Space to pan while using any tool.');
    case 'Land':
      toggle({ Raise: 'mountain-snow', Lower: 'waves' }, landMode, (v) => (landMode = v));
      break;
    case 'Paths':
      dropdown(pathOptions, pathStyle, (v) => (pathStyle = v), 'Path style');
      break;
    case 'Labels':
      dropdown(labelOptions, labelType, (v) => (labelType = v), 'Lettering');
      break;
  }
  const range = {
    Land: ['Brush size', 10, 340],
    Labels: ['Font size', 10, 100],
    Paths: ['Width', 1, 20],
    Rivers: ['Width', 1, 20],
    Eraser: ['Brush size', 8, 180],
  }[tool];
  slider(range[0], settings[tool], range[1], range[2], (v) => (settings[tool] = v));
  paragraph(
    {
      Land: 'Paint land in the sea or lower it to carve bays and lakes. The coastline updates after each stroke.',
      Labels: 'Click the map to name a place. Use Select to rotate the lettering or add notes.',
      Paths: 'Drag to trace a route between places.',
      Rivers: 'Drag from a source to the sea to draw a river.',
      Eraser: 'Drag over visible symbols, labels and routes to remove them. To erase land, use Land → Lower.',
    }[tool],
  );
}
function position() {
  const w = view.clientWidth,
    h = view.clientHeight;
  const base = Math.max(w / W, h / H);
  scale = base * zoom;
  const limit = (offset, dim, screen) =>
    Math.min(
      Math.max(0, (dim * scale - screen) / 2 + screen * 0.3),
      Math.max(Math.min(0, (screen - dim * scale) / 2 - screen * 0.3), offset),
    );
  panX = limit(panX, W, w);
  panY = limit(panY, H, h);
  const paper = $('#paper');
  paper.style.width = W + 'px';
  paper.style.height = H + 'px';
  paper.style.transform = `translate(${(w - W * scale) / 2 + panX}px,${(h - H * scale) / 2 + panY}px) scale(${scale})`;
  $('#percent').textContent = Math.round(zoom * 100) + '%';
}
function reset(fit = false) {
  panX = panY = 0;
  const a = view.clientWidth / W,
    b = view.clientHeight / H;
  zoom = fit ? Math.min(a, b) / Math.max(a, b) : 1;
  position();
}
function magnify(f, x = 0, y = 0) {
  const prev = zoom;
  zoom = Math.min(5, Math.max(0.15, zoom * f));
  panX = x - ((x - panX) * zoom) / prev;
  panY = y - ((y - panY) * zoom) / prev;
  position();
}
new ResizeObserver(position).observe(view);
$('#more').onclick = () => magnify(1.2);
$('#less').onclick = () => magnify(1 / 1.2);
$('#fit').onclick = () => reset(true);
$('#percent').onclick = () => reset();
view.onwheel = (e) => {
  e.preventDefault();
  if (gesture) return;
  const b = view.getBoundingClientRect();
  magnify(Math.exp(-e.deltaY * 0.0015), e.clientX - b.x - b.width / 2, e.clientY - b.y - b.height / 2);
};
function coords(e) {
  const rect = map.getBoundingClientRect();
  return [(e.clientX - rect.x) / scale, (e.clientY - rect.y) / scale];
}
function preview(cursor) {
  if (!doc) return;
  ctx.clearRect(0, 0, width, height);
  ctx.save();
  ctx.scale(resolution, resolution);
  if (selected) {
    ctx.strokeStyle = '#25333c';
    ctx.lineWidth = 1.5 / scale;
    ctx.setLineDash([5 / scale, 3 / scale]);
    if (selected.points) drawLine(ctx, { ...selected, layer: 'paths', style: 'trail', size: 2 / scale });
    else {
      ctx.save();
      ctx.translate(selected.x, selected.y);
      ctx.rotate(((selected.angle || 0) * Math.PI) / 180);
      const info = labelStyle(selected);
      ctx.font = info.font;
      ctx.letterSpacing = info.spacing;
      const [w, h] = selected.id != null ? dimensions(selected) : [ctx.measureText(info.text).width, info.px];
      ctx.strokeRect(-w / 2 - 5, -h / 2 - 5, w + 10, h + 10);
      ctx.restore();
    }
    ctx.setLineDash([]);
  }
  if (gesture?.stroke) {
    const s = gesture.stroke;
    if (tool === 'Land') {
      ctx.globalAlpha = 0.8;
      ctx.strokeStyle = s.erase ? '#86b9bf' : '#e8d5a4';
      ctx.lineWidth = s.size;
      ctx.lineCap = ctx.lineJoin = 'round';
      ctx.beginPath();
      ctx.moveTo(s.points[0], s.points[1]);
      ctx.lineTo(s.points[0], s.points[1]);
      for (let i = 2; i < s.points.length; i += 2) ctx.lineTo(s.points[i], s.points[i + 1]);
      ctx.stroke();
    } else drawLine(ctx, s);
  }
  if (cursor && !space && gesture?.type !== 'pan') {
    const [x, y] = cursor;
    if (tool === 'Symbols' && !gesture) {
      ctx.globalAlpha = 0.68;
      drawSymbol(ctx, { id: stampId, x, y, size: settings.Symbols });
    } else if (['Land', 'Eraser'].includes(tool)) {
      ctx.beginPath();
      ctx.arc(x, y, settings[tool] / 2, 0, Math.PI * 2);
      ctx.strokeStyle = '#fff9';
      ctx.lineWidth = 3 / scale;
      ctx.stroke();
      ctx.strokeStyle = '#292823';
      ctx.lineWidth = 1 / scale;
      ctx.stroke();
    }
  }
  ctx.restore();
}
function place(x, y) {
  const id = stampId,
    size = settings.Symbols * (mode === 'Brush' ? 0.7 + Math.random() * 0.5 : 1);
  doc.items.push({ layer: 'symbols', id, x, y, size, name: '', note: '' });
  gesture.last = [x, y];
  const c = map.getContext('2d');
  c.save();
  c.scale(resolution, resolution);
  drawSymbol(c, doc.items.at(-1));
  c.restore();
}
function eraseAt(x, y) {
  const hit = hitTest(ctx, doc, x, y, settings.Eraser / 2);
  if (hit) {
    doc.items.splice(doc.items.indexOf(hit), 1);
    refresh();
  }
}
function reveal(layer) {
  doc.hidden = doc.hidden.filter((k) => k !== layer);
}
view.onpointerdown = (e) => {
  if (gesture || e.target.closest('button,#zoom') || e.button > 1) return;
  if (!$('#menu').hidden) {
    closeMenu();
    return;
  }
  document.activeElement.blur();
  if (e.button === 1 || space || tool === 'Pan' || e.target !== map) {
    gesture = { type: 'pan', x: e.clientX - panX, y: e.clientY - panY };
    view.setPointerCapture(e.pointerId);
    map.style.cursor = 'grabbing';
    return;
  }
  const [x, y] = coords(e);
  if (tool === 'Labels') {
    ask('Add label', 'Place name', '', (name) => {
      const item = {
        layer: 'labels',
        x,
        y,
        size: settings.Labels,
        name,
        note: '',
        style: labelType,
        angle: 0,
      };
      edit(() => {
        reveal('labels');
        doc.items.push(item);
      });
      choose('Select', item);
    });
    return;
  }
  if (['Select', 'Atlas'].includes(tool)) {
    const hit = hitTest(ctx, doc, x, y);
    choose('Select', hit);
    if (!hit) return;
  }
  view.setPointerCapture(e.pointerId);
  gesture = { type: tool, before: JSON.stringify(doc), x, y };
  if (tool === 'Select') gesture.origin = structuredClone(selected);
  if (tool === 'Symbols') {
    reveal('symbols');
    place(x, y);
  }
  if (tool === 'Eraser') eraseAt(x, y);
  if (['Land', 'Paths', 'Rivers'].includes(tool)) {
    reveal(tool.toLowerCase());
    gesture.stroke = { points: [x, y], size: settings[tool] };
    if (tool === 'Land')
      Object.assign(gesture.stroke, { erase: landMode === 'Lower', seed: Date.now() >>> 0 });
    else
      Object.assign(gesture.stroke, {
        layer: tool.toLowerCase(),
        style: tool === 'Rivers' ? 'river' : pathStyle,
      });
  }
  preview();
};
view.onpointermove = (e) => {
  if (gesture?.type === 'pan') {
    panX = e.clientX - gesture.x;
    panY = e.clientY - gesture.y;
    position();
    return;
  }
  const [x, y] = coords(e);
  if (!gesture) {
    preview(e.target === map ? [x, y] : null);
    return;
  }
  if (x < 0 || x > W || y < 0 || y > H) return;
  if (gesture.stroke) {
    const p = gesture.stroke.points;
    if (Math.hypot(x - p.at(-2), y - p.at(-1)) > 2) p.push(x, y);
  }
  if (tool === 'Symbols' && mode === 'Brush') {
    const [u, v] = gesture.last;
    if (Math.hypot(x - u, y - v) > settings.Symbols * 0.48) place(x, y);
  }
  if (tool === 'Select') {
    const o = gesture.origin,
      dx = x - gesture.x,
      dy = y - gesture.y;
    if (o.points) selected.points = o.points.map((n, i) => n + (i % 2 ? dy : dx));
    else {
      selected.x = o.x + dx;
      selected.y = o.y + dy;
    }
    refresh();
  }
  if (tool === 'Eraser') eraseAt(x, y);
  preview([x, y]);
};
view.onpointerleave = () => {
  if (!gesture) preview();
};
function finish() {
  if (!gesture) return;
  const { stroke, before, type } = gesture;
  gesture = null;
  if (type === 'pan') {
    map.style.cursor =
      space || tool === 'Pan' ? 'grab' : tool === 'Select' || tool === 'Atlas' ? 'default' : 'crosshair';
    return;
  }
  if (stroke) {
    if (tool === 'Land') doc.terrain.push(stroke);
    else if (stroke.points.length >= 4) doc.items.push(stroke);
  }
  commit(before, tool === 'Land');
  preview();
}
view.onpointerup = view.onpointercancel = view.onlostpointercapture = finish;
const dialog = $('dialog'),
  form = $('form');
function modal(title, html, action, done) {
  form.innerHTML = `<h2>${title}</h2>${html}<div class="row">${action ? '<button type="button" id="cancel">Cancel</button>' : ''}<button class="primary">${action || 'Close'}</button></div>`;
  if (action) $('#cancel').onclick = () => dialog.close();
  form.onsubmit = (e) => {
    e.preventDefault();
    dialog.close();
    done?.();
  };
  dialog.showModal();
}
function ask(title, label, value, done) {
  modal(
    title,
    `<label>${label}<input maxlength="60" required pattern=".*\\S.*" autocomplete="off"></label>`,
    title === 'New map' ? 'Create map' : 'Apply',
    () => done(form.querySelector('input').value.trim()),
  );
  const input = form.querySelector('input');
  input.value = value;
  input.select();
}
function replaceMap(next) {
  const before = JSON.stringify(doc);
  doc = next;
  selected = null;
  commit(before, true);
  choose('Symbols');
  reset(true);
}
$('#file').onclick = () => {
  $('#menu').hidden = !$('#menu').hidden;
  $('#file').ariaExpanded = String(!$('#menu').hidden);
};
function closeMenu() {
  $('#menu').hidden = true;
  $('#file').ariaExpanded = 'false';
}
document.addEventListener('click', (e) => {
  if (!e.target.closest('#file')) closeMenu();
});
$('#rename').onclick = () => ask('Rename map', 'Map name', doc.name, (name) => edit(() => (doc.name = name)));
$('#new').onclick = () =>
  ask('New map', 'Map name', 'Untitled map', (name) => {
    replaceMap(blankMap(name));
    choose('Land');
  });
$('#example').onclick = () =>
  modal(
    'Load the Elden Isles?',
    '<p>This replaces the current draft. Save a project file first to keep your work. You can also undo this change.</p>',
    'Load example',
    () => replaceMap(exampleMap()),
  );
function download(blob, ext) {
  if (!blob) return toast('Could not create the file.');
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = (doc.name.replace(/[\\/:*?"<>|]/g, '-') || 'Map') + '.' + ext;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 60000);
}
$('#save').onclick = () => download(new Blob([JSON.stringify(doc)], { type: 'application/json' }), 'quill');
$('#export').onclick = () => {
  modal(
    'Export map',
    `<label>PNG image<select><option value="2">2800 × 2100 px</option><option value="1">1400 × 1050 px</option></select></label><p>Includes visible layers and the entire map. Atlas notes stay in your project.</p>`,
    'Export PNG',
    () => {
      const size = Number(form.querySelector('select').value);
      const image = surface(W * size, H * size);
      image.getContext('2d').drawImage(map, 0, 0, image.width, image.height);
      image.toBlob((blob) => download(blob, 'png'));
    },
  );
};
function parseMap(content) {
  const m = JSON.parse(content);
  function check(ok) {
    if (!ok) throw Error('Invalid map');
  }
  const point = (n) => Number.isFinite(n) && Math.abs(n) < 10000;
  const string = (v, n) => typeof v === 'string' && v.length <= n;
  check(m.version === 1 && string(m.name, 60) && typeof m.compass === 'boolean');
  check(Array.isArray(m.hidden) && m.hidden.every((k) => Object.hasOwn(layers, k)));
  check(Array.isArray(m.terrain) && Array.isArray(m.items) && m.items.length < 50000);
  function line(it) {
    check(
      Array.isArray(it.points) &&
        it.points.length >= 2 &&
        it.points.length % 2 === 0 &&
        it.points.every(point),
    );
  }
  let work = 0;
  for (const it of m.terrain) {
    line(it);
    check(
      Number.isInteger(it.seed) &&
        typeof it.erase === 'boolean' &&
        (it.size === 0 || (it.size >= 10 && it.size <= 340 && Number.isFinite(it.size))),
    );
    const p = it.points;
    for (let i = 0; i < p.length; i += 2) work += 1 + Math.hypot(p[i] - p.at(i - 2), p[i + 1] - p.at(i - 1));
    check(work < 2000000);
  }
  for (const it of m.items) {
    check(Number.isFinite(it.size) && it.size >= 1 && it.size <= 340);
    if (['paths', 'rivers'].includes(it.layer)) {
      line(it);
      check(!it.name);
      continue;
    }
    check(point(it.x) && point(it.y) && string(it.name, 60) && string(it.note, 4000) && !it.points);
    if (it.layer === 'symbols') check(Number.isInteger(it.id) && it.id >= 0 && it.id < symbols.length);
    else check(it.layer === 'labels' && Object.hasOwn(labelOptions, it.style) && point(it.angle));
  }
  return m;
}
$('#open').onclick = () => $('#load').click();
$('#load').onchange = async (e) => {
  const file = e.target.files[0];
  e.target.value = '';
  if (!file) return;
  try {
    if (file.size > 12e6) throw Error();
    const next = parseMap(await file.text());
    modal(
      'Open project?',
      '<p>This replaces the current draft. Save a copy first if you need to keep it. You can undo after opening.</p>',
      'Open project',
      () => replaceMap(next),
    );
  } catch {
    toast('Choose a valid Quillmere project under 12 MB.');
  }
};
$('#help').onclick = () =>
  modal(
    'Using Quillmere',
    `<p>Open the map title menu to start a new world or open a project. Save creates an editable .quill file. This device keeps one local draft.</p>
<p>Use Select to move places and write atlas notes. Drag with the brush to plant a forest. Paint with Land to raise islands or carve lakes.</p>
<div class="stack">${[
      ['Pan', 'Space + drag'],
      ['Zoom', 'Scroll'],
      ['Fit map / reset', 'F / 0'],
      ['Select / Symbols', 'V / S'],
      ['Land / Rivers / Paths', 'L / R / P'],
      ['Labels / Eraser', 'T / E'],
      ['Atlas / Inspector', 'A / Tab'],
      ['Undo / Redo', 'Ctrl Z / Ctrl Shift Z'],
      ['Save / Open', 'Ctrl S / Ctrl O'],
    ]
      .map(([title, key]) => `<div class="row">${title}<kbd>${key}</kbd></div>`)
      .join('')}</div>`,
  );
window.onkeydown = (e) => {
  if (dialog.open) return;
  const key = e.key.toLowerCase();
  if ((e.ctrlKey || e.metaKey) && key === 's') {
    e.preventDefault();
    document.activeElement.blur();
    $('#save').click();
    return;
  }
  if (e.target.matches('input,select,textarea')) {
    if (['escape', 'enter'].includes(key) && !e.target.matches('textarea')) e.target.blur();
    if (key === 'escape') e.target.blur();
    return;
  }
  if (gesture) return;
  if (e.ctrlKey || e.metaKey) {
    const cmd = { s: 'save', o: 'open', z: e.shiftKey ? 'redo' : 'undo', y: 'redo' }[key];
    if (cmd) {
      e.preventDefault();
      $('#' + cmd).click();
    }
    return;
  }
  if (key === ' ') {
    e.preventDefault();
    space = true;
    map.style.cursor = 'grab';
    preview();
    return;
  }
  if (e.repeat) return;
  const match = Object.keys(tools).find((t) => tools[t][1].toLowerCase() === key);
  if (match) choose(match);
  if (key === 'escape') {
    closeMenu();
    choose('Select');
  }
  if (key === 'delete') removeSelection();
  if (key === 'tab') {
    e.preventDefault();
    setSidebar($('aside').hidden);
  }
  const id = { a: 'atlas', f: 'fit', 0: 'percent', '+': 'more', '=': 'more', '-': 'less', '?': 'help' }[key];
  if (id) $('#' + id).click();
};
function releaseSpace() {
  space = false;
  map.style.cursor = tool === 'Pan' ? 'grab' : ['Select', 'Atlas'].includes(tool) ? 'default' : 'crosshair';
}
window.onkeyup = (e) => {
  if (e.key === ' ') releaseSpace();
};
window.onblur = () => {
  finish();
  releaseSpace();
};
async function start() {
  await loadArtwork();
  try {
    doc = parseMap(localStorage.getItem(storageKey));
  } catch {
    doc = exampleMap();
  }
  choose('Symbols');
  layerPanel();
  reset();
  refresh(true);
  saveDraft();
  if (innerWidth <= 670) {
    setSidebar(false);
    reset(true);
  }
  document.body.dataset.ready = 'true';
}
start();
