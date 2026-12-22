// Assemble a local, uninstalled Windows app using the pinned Electron distribution.
const fs = require('node:fs');
const path = require('node:path');
if (process.platform !== 'win32') throw Error('Build the Windows folder on Windows.');
const runtime = path.dirname(require('electron'));
const dest = path.join(__dirname, 'dist', 'Quillmere');
const application = path.join(dest, 'resources', 'app');
fs.cpSync(runtime, dest, {
  recursive: true,
  filter: (src) => !['electron.exe', 'default_app.asar'].includes(path.basename(src)),
});
fs.copyFileSync(path.join(runtime, 'electron.exe'), path.join(dest, 'Quillmere.exe'));
fs.mkdirSync(application, { recursive: true });
for (const file of [
  'package.json',
  'desktop.cjs',
  'index.html',
  'editor.css',
  'world.js',
  'terrain.js',
  'art.js',
  'editor.js',
  'assets',
]) {
  fs.cpSync(path.join(__dirname, file), path.join(application, file), { recursive: true });
}
console.log('Ready to launch', path.join(dest, 'Quillmere.exe'));
