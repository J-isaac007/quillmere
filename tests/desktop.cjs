const { _electron } = require('playwright-core');
const path = require('node:path');
const fs = require('node:fs');
const assert = require('node:assert/strict');
async function checkDesktop() {
  fs.mkdirSync('tests/output', { recursive: true });
  const app = await _electron.launch({
    executablePath: path.resolve('dist/Quillmere/Quillmere.exe'),
    args: ['--user-data-dir=' + path.resolve('tests/output/desktop-profile')],
    timeout: 15000,
  });
  try {
    const page = await app.firstWindow();
    await page.waitForSelector('body[data-ready]', { timeout: 10000 });
    const name = await page.title();
    assert.ok(name.endsWith('Quillmere'));
    const pixel = await page.evaluate(
      () => document.querySelector('#map').getContext('2d').getImageData(300, 400, 1, 1).data[3],
    );
    assert.equal(pixel, 255);
    await page.mouse.move(5, 5);
    await page.screenshot({ path: 'tests/output/desktop.png' });
    await page.click('#atlas');
    assert.ok((await page.locator('.entry').count()) > 3);
    await page.screenshot({ path: 'tests/output/atlas.png' });
    console.log('Packaged desktop editor and atlas loaded', name);
  } finally {
    await app.close();
  }
}
checkDesktop().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
