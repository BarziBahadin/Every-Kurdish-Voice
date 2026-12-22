// Draws the page and one picture per idea with headless Chrome. No simulator.
// Run: node .scratch/ui-v3/render.mjs <folder that has playwright-core> <folder for check pictures> [round-2.html]
import { createRequire } from 'module';
import { fileURLToPath } from 'url';
const { chromium } = createRequire(process.argv[2] + '/')('playwright-core');
const here = fileURLToPath(new URL('.', import.meta.url)), out = process.argv[3], file = process.argv[4] || 'index.html';
const b = await chromium.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' });
for (const w of [1440, 768, 390]) for (const colorScheme of ['light', 'dark']) {
  const p = await b.newPage({ viewport: { width: w, height: 900 }, colorScheme });
  p.on('pageerror', e => console.log('ERROR', e.message));
  await p.goto('file://' + here + file);
  console.log(w, colorScheme, 'sideways scroll:', await p.evaluate(() => document.documentElement.scrollWidth - innerWidth));
  await p.screenshot({ path: `${out}/page-${w}-${colorScheme}.png`, fullPage: true });
  await p.close();
}
const z = await b.newPage({ viewport: { width: 390, height: 844 }, colorScheme: 'dark' });
await z.goto('file://' + here + file);
await z.locator('.open').nth(4).click();
await z.screenshot({ path: `${out}/enlarged-390.png` });
const p = await b.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2, colorScheme: 'light' });
await p.goto('file://' + here + file);
// Every text: size, contrast against the nearest solid fill, and whether it spills out of the phone or its box.
console.log(await p.evaluate(() => {
  const lum = c => { const [r, g, b] = c.map(v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4); return .2126 * r + .7152 * g + .0722 * b };
  const rgb = s => s.match(/[\d.]+/g).map(Number), bad = [];
  document.querySelectorAll('.ph:not(.old)').forEach((ph, n) => {
    const box = ph.getBoundingClientRect(), k = box.width / 402;
    ph.querySelectorAll('*').forEach(e => {
      const t = [...e.childNodes].filter(x => x.nodeType === 3 && x.data.trim());
      if (!t.length || e.closest('.sb')) return;
      const cs = getComputedStyle(e); let a = e, bg;
      while (a) { const c = rgb(getComputedStyle(a).backgroundColor); if (c.length === 3 || c[3] === 1) { bg = c; break } a = a.parentElement }
      const [x, y] = [lum(rgb(cs.color)), lum(bg)], r = (Math.max(x, y) + .05) / (Math.min(x, y) + .05);
      const range = document.createRange(); range.selectNodeContents(e); const q = range.getBoundingClientRect(), pr = e.parentElement.getBoundingClientRect(), er = e.getBoundingClientRect();
      const why = [parseFloat(cs.fontSize) < 20 && 'small ' + cs.fontSize, r < 4.5 && 'contrast ' + r.toFixed(1), (q.left < box.left + 4 * k || q.right > box.right - 4 * k || q.bottom > box.bottom) && 'off phone', cs.display !== 'inline' && (q.width > er.width + 1 || q.height > er.height + 1) && 'spills'].filter(Boolean);
      if (why.length) bad.push(`phone ${n}: ${t[0].data.trim()} ${why}`);
    });
    [...ph.children].forEach(c => { if (c.getBoundingClientRect().bottom > box.bottom + 1 || c.scrollHeight > c.clientHeight + 2) bad.push(`phone ${n}: overflow ${c.className} ${c.scrollHeight - c.clientHeight}`) });
    ph.querySelectorAll('.help,.cmd,.say,.stop,.gear,.yes,.no,.pair>div,.ans span,.tile,.read,.who,.talk,.main,.sec,.nav,.ear,.opt,.next,.fam,.yn>div').forEach(c => { const r = c.getBoundingClientRect(); if (Math.min(r.width, r.height) / k < 59.5) bad.push(`phone ${n}: target ${c.className} ${(r.width / k) | 0}x${(r.height / k) | 0}`) });
  });
  return bad.join('\n') || 'text, contrast, targets: all pass';
}));
if (file !== 'index.html') {
  await p.screenshot({ path: here + file.replace('.html', '.png'), fullPage: true });
  await b.close();
  process.exit();
}
await p.addStyleTag({ content: ':root{--s:.6!important}main{padding:0!important}h1,main>p{display:none}.ideas{display:block!important}.idea{display:block!important;width:1580px;padding:32px 36px;border:0;background:#fff}.set{grid-template-columns:repeat(6,max-content)!important}.idea>p{max-width:none;font-size:20px}' });
await p.setViewportSize({ width: 1600, height: 900 });
for (const id of ['one', 'faces', 'today']) await p.locator('#' + id).screenshot({ path: `${here}idea-${id}.png` });
await b.close();
