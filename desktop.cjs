const { app, BrowserWindow, Menu } = require('electron');
const path = require('node:path');
app.setName('Quillmere');
app.enableSandbox();
if (!app.requestSingleInstanceLock()) app.quit();
else {
  let window;
  function openEditor() {
    window = new BrowserWindow({
      width: 1440,
      height: 940,
      minWidth: 880,
      minHeight: 640,
      backgroundColor: '#1d2128',
      show: false,
      webPreferences: { nodeIntegration: false, contextIsolation: true, sandbox: true },
    });
    window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
    window.webContents.on('will-navigate', (e) => e.preventDefault());
    window.on('closed', () => {
      window = null;
    });
    window.once('ready-to-show', () => window.show());
    window.loadFile(path.join(__dirname, 'index.html'));
  }
  app.on('second-instance', () => {
    if (!window) return;
    if (window.isMinimized()) window.restore();
    window.focus();
  });
  app.whenReady().then(() => {
    Menu.setApplicationMenu(null);
    openEditor();
    app.on('activate', () => {
      if (!window) openEditor();
    });
  });
  app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') app.quit();
  });
}
