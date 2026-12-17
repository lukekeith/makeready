// Renders every lesson theme's five pages (cover, text, Bible, poll, write) from lesson-themes-proof.html as
// reference images for the walk. Usage: node docs/features/lesson-theme-picker/render-proof.cjs <proof.html> <outDir>
const { chromium } = require(require('path').resolve(__dirname, '../../../node_modules/playwright'));
const fs = require('fs');
const path = require('path');

(async () => {
  const [src, out] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1400, height: 1000 }, deviceScaleFactor: 3 });
  await page.goto('file://' + src, { waitUntil: 'networkidle', timeout: 120000 });
  await page.evaluate(() => document.fonts.ready);
  await page.addStyleTag({ content: `
    .lt-card { content-visibility: visible !important; contain-intrinsic-size: none !important; }
    .lt-strip .phone { box-shadow: none !important; border-radius: 0 !important; transform: none !important; }
    [data-ref]::after { display: none !important; }
  ` });
  await page.waitForTimeout(800);
  const ids = await page.$$eval('.lt-card', els => els.map(e => e.getAttribute('data-short').replace('lesson/', '')));
  const manifest = [];
  for (const id of ids) {
    const card = await page.$(`.lt-card[data-short="lesson/${id}"]`);
    const phones = await card.$$('.lt-strip .phone');
    const kinds = ['cover', 'text', 'bible', 'poll', 'write'];
    const want = kinds.length;
    for (let i = 0; i < want; i++) {
      await phones[i].scrollIntoViewIfNeeded();
      const file = path.join(out, `${id}--${kinds[i]}.jpg`);
      await phones[i].screenshot({ path: file, type: 'jpeg', quality: 86 });
      manifest.push(file);
    }
  }
  const size = await page.$eval('.lt-strip .phone', e => [e.getBoundingClientRect().width, e.getBoundingClientRect().height]);
  fs.writeFileSync(path.join(out, 'manifest.json'), JSON.stringify({ ids, size, files: manifest.map(f => path.basename(f)) }, null, 1));
  console.log(JSON.stringify({ count: ids.length, files: manifest.length, size }));
  await browser.close();
})().catch(e => { console.error(e); process.exit(1); });
