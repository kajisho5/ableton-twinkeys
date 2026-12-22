// SVG を Chromium で PNG にする：node shot.cjs <フォルダ>
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
(async () => {
  const dir = path.resolve(process.argv[2]); const b = await chromium.launch();
  for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.svg'))) {
    const svg = fs.readFileSync(path.join(dir, f), 'utf8'); const [, w, h] = svg.match(/width="(\d+)" height="(\d+)"/);
    const p = await b.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 2 });
    await p.setContent(`<body style="margin:0">${svg}</body>`); await p.screenshot({ path: path.join(dir, f.replace('.svg', '.png')) }); await p.close();
  }
  await b.close();
})();
