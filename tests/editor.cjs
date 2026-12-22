const { chromium } = require('playwright-core');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const path = require('node:path');
async function test() {
  fs.mkdirSync('tests/output', { recursive: true });
  const browser = await chromium.launch({ channel: process.env.CHANNEL || 'msedge', headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
    const errors = [];
    page.on('pageerror', (e) => {
      console.error(e);
      errors.push(e);
    });
    page.on('console', (m) => {
      if (m.type() === 'error') console.log(m.text());
    });
    page.setDefaultTimeout(6000);
    await page.goto(pathToFileURL(path.resolve('index.html')).href);
    await page.waitForSelector('body[data-ready]');
    await page.screenshot({ path: 'tests/output/editor.png' });
    const draft = () => page.evaluate(() => JSON.parse(localStorage.getItem('quillmere-draft-v1')));
    const sample = await draft();
    const click = (s) => page.locator(s).click();
    const key = (k) => page.keyboard.press(k);
    const pixels = () =>
      page.evaluate(() =>
        Array.from(document.querySelector('#map').getContext('2d').getImageData(1300, 1000, 1, 1).data),
      );
    assert.ok((await pixels())[3] === 255);
    assert.ok(sample.items.length > 100);
    const tiles = await page.locator('.tile').all();
    assert.equal(tiles.length, 16);
    const first = await tiles[0].boundingBox(),
      next = await tiles[3].boundingBox();
    assert.ok(next.y > first.y + first.height);
    await page.setViewportSize({ width: 1280, height: 720 });
    await page.screenshot({ path: 'tests/output/small.png' });
    await page.setViewportSize({ width: 1440, height: 900 });
    await click('#file');
    await click('#new');
    await page.fill('dialog input', 'Test World');
    await key('Enter');
    assert.equal((await draft()).items.length, 0);
    const drag = async (x, y, u, v) => {
      await page.mouse.move(x, y);
      await page.mouse.down();
      await page.mouse.move(u, v, { steps: 8 });
      await page.mouse.up();
    };
    const sea = await pixels();
    await drag(450, 460, 710, 460);
    assert.equal((await draft()).terrain.length, 1);
    assert.notDeepEqual(await pixels(), sea);
    await click('button:has-text("Lower")');
    await page.mouse.click(575, 460);
    const water = await pixels();
    assert.ok(water[2] > water[0]);
    await key('Control+z');
    assert.equal((await draft()).terrain.length, 1);
    await key('Control+Shift+z');
    assert.equal((await draft()).terrain.length, 2);
    await key('r');
    await drag(600, 480, 640, 530);
    await key('p');
    await drag(650, 340, 800, 370);
    await key('s');
    await page.fill('input[type=search]', 'Tower');
    await click('.tile[title=Tower]');
    await page.mouse.click(470, 450);
    assert.equal((await draft()).items.at(-1).id, 2);
    await key('v');
    await drag(470, 450, 520, 451);
    await page.fill('#panel input:not([type=range])', 'Gate');
    await page.fill('textarea', 'A hidden gate');
    await click('#atlas');
    await click('.entry');
    assert.equal(await page.inputValue('textarea'), 'A hidden gate');
    await key('0');
    await key('t');
    await page.mouse.click(690, 390);
    await page.fill('dialog input', 'Green Hills');
    await key('Enter');
    assert.equal((await draft()).items.at(-1).name, 'Green Hills');
    await click('button[title="Hide Labels"]');
    assert.deepEqual((await draft()).hidden, ['labels']);
    await click('button[title="Show Labels"]');
    const saved = await draft();
    const download = page.waitForEvent('download');
    await click('#save');
    const file = await download;
    assert.equal(file.suggestedFilename(), 'Test World.quill');
    assert.deepEqual(JSON.parse(fs.readFileSync(await file.path(), 'utf8')), saved);
    await key('e');
    await page.mouse.click(690, 390);
    assert.equal((await draft()).items.length, 3);
    await page.setInputFiles('#load', await file.path());
    await click('dialog button.primary');
    assert.deepEqual(await draft(), saved);
    await page.reload();
    await page.waitForSelector('body[data-ready]');
    assert.deepEqual(await draft(), saved);
    await click('#export');
    const exported = page.waitForEvent('download');
    await click('dialog button.primary');
    const png = fs.readFileSync(await (await exported).path());
    assert.equal(png.readUInt32BE(16), 2800);
    assert.equal(png.readUInt32BE(20), 2100);
    assert.ok(png.length > 100000);
    await page.setInputFiles('#load', {
      name: 'bad.quill',
      mimeType: 'application/json',
      buffer: Buffer.from('{}'),
    });
    await page.waitForSelector('#toast');
    assert.deepEqual(await draft(), saved);
    assert.equal(errors.length, 0);
    console.log('Editor workflow, project round trip and PNG export passed');
  } finally {
    await browser.close();
  }
}
test().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
