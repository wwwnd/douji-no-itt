const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const [html, outdir, scale, ...shots] = process.argv.slice(2);
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 844, height: 390 }, deviceScaleFactor: +scale });
  const fails = [];
  p.on('pageerror', e => fails.push(e.message));
  for (const s of shots) {
    await p.goto('file://' + path.resolve(html) + '?' + s);
    await p.waitForSelector('body[data-ready="1"]', { timeout: 15000 }).catch(() => fails.push('timeout ' + s));
    const chk = await p.evaluate(() => window.__check || []);
    const bad = chk.filter(c => !c.ok);
    console.log(s, 'tap', chk.length, 'NG', bad.length, bad.map(b => `${b.t}(${b.x|0},${b.y|0},${b.w|0}x${b.h|0})`).join(' '));
    await p.screenshot({ path: `${outdir}/${s.replace(/[=&]/g, '_')}.png` });
  }
  console.log('errors', fails);
  await b.close();
})();
