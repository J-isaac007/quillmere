// One-way import of existing art and the reference document. No Node dependency at runtime.
const fs = require('node:fs');
const read = path => fs.readFileSync(path, 'utf8');
const path = 'godot/art/';
fs.mkdirSync(path + 'icons', { recursive: true });
for (const file of fs.readdirSync('assets')) {
  if (/\.(woff2|png|svg|txt)$/.test(file)) fs.copyFileSync('assets/' + file, path + file);
}
const icons = JSON.parse(read('assets/icons.js').split('const icons = ')[1].trim().replace(/;$/, ''));
for (const [key, contents] of Object.entries(icons)) {
  fs.writeFileSync(path + 'icons/' + key + '.svg', `<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${contents}</svg>`);
}
const world = require('node:vm').runInNewContext(read('world.js') + '\nexampleMap()');
fs.writeFileSync('godot/elden.quill', JSON.stringify(world));
