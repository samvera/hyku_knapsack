// Lists the tenants a Hyku site shows on its global index page (the admin
// host's institution list) and writes their base URLs to tenants.json.
//
//   SMOKE_ROOT_URL=https://admin.example.org npm run tenants
//
// Only public tenants appear there; add others through SMOKE_EXTRA_TENANTS
// (comma-separated base URLs).
import fs from 'node:fs';
import { chromium } from '@playwright/test';

const root = process.env.SMOKE_ROOT_URL;
if (!root) {
  console.error('Set SMOKE_ROOT_URL to the site\'s admin (global index) URL.');
  process.exit(1);
}

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ ignoreHTTPSErrors: process.env.SMOKE_IGNORE_HTTPS_ERRORS === 'true' });
  const response = await page.goto(root);
  if (!response || response.status() !== 200) {
    throw new Error(`${root} returned ${response ? response.status() : 'no response'}`);
  }

  const rootHost = new URL(root).host;
  const hrefs = await page.locator('main a[href], #content-wrapper a[href], .institution a[href]').evaluateAll(
    (links) => links.map((link) => link.href),
  );
  const discovered = hrefs
    .map((href) => { try { return new URL(href); } catch { return null; } })
    .filter((url) => url && /^https?:$/.test(url.protocol) && url.host !== rootHost)
    .map((url) => url.origin);
  const extra = (process.env.SMOKE_EXTRA_TENANTS || '').split(',').map((url) => url.trim().replace(/\/+$/, '')).filter(Boolean);
  const tenants = [...new Set([...discovered, ...extra])].sort();

  if (tenants.length === 0) throw new Error(`Found no tenant links on ${root}`);
  fs.writeFileSync('tenants.json', `${JSON.stringify(tenants, null, 2)}\n`);
  console.log(`${tenants.length} tenants:\n${tenants.join('\n')}`);
} finally {
  await browser.close();
}
