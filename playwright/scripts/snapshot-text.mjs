// Saves the visible text of a few fixed pages per tenant, to diff after a
// deploy against a copy saved before it (scripts/diff-text.mjs).
//
//   SMOKE_TENANTS=https://a.example.org,https://b.example.org \
//   node scripts/snapshot-text.mjs snapshots/before
//
// The pages are SMOKE_TEXT_PAGES (comma-separated paths), by default the
// homepage and a search results page, plus SMOKE_TEXT_WORK_PATH when set (a
// work page that exists on every tenant, e.g. one per knapsack's QA fixture).
import fs from 'node:fs';
import path from 'node:path';
import { chromium } from '@playwright/test';
import { tenants } from '../lib/tenants.mjs';

const outDir = process.argv[2];
if (!outDir) {
  console.error('Usage: node scripts/snapshot-text.mjs <output directory>');
  process.exit(1);
}

const pages = (process.env.SMOKE_TEXT_PAGES || '/,/catalog?q=&search_field=all_fields').split(',').map((p) => p.trim()).filter(Boolean);
if (process.env.SMOKE_TEXT_WORK_PATH) pages.push(process.env.SMOKE_TEXT_WORK_PATH);

// One file per tenant and page, named from both, e.g. a.example.org__catalog.txt.
const fileFor = (tenant, pagePath) => {
  const slug = pagePath.replace(/[?#].*$/, '').replace(/[^a-z0-9]+/gi, '_').replace(/^_|_$/g, '') || 'home';
  return path.join(outDir, `${new URL(tenant).host}__${slug}.txt`);
};

fs.mkdirSync(outDir, { recursive: true });
const browser = await chromium.launch();
try {
  const context = await browser.newContext({ ignoreHTTPSErrors: process.env.SMOKE_IGNORE_HTTPS_ERRORS === 'true' });
  for (const tenant of tenants()) {
    for (const pagePath of pages) {
      const page = await context.newPage();
      const url = `${tenant}${pagePath}`;
      try {
        const response = await page.goto(url, { waitUntil: 'networkidle' });
        const title = await page.title();
        const text = await page.locator('body').innerText();
        fs.writeFileSync(fileFor(tenant, pagePath), `# ${url} (${response ? response.status() : 'no response'})\n# title: ${title}\n\n${text}\n`);
      } catch (error) {
        fs.writeFileSync(fileFor(tenant, pagePath), `# ${url} (error)\n\n${error.message}\n`);
      } finally {
        await page.close();
      }
    }
  }
} finally {
  await browser.close();
}
console.log(`Saved ${fs.readdirSync(outDir).length} page texts to ${outDir}`);
