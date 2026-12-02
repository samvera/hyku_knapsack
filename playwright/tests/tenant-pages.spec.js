import { test, expect } from '@playwright/test';
import { tenants, literalsInChrome } from '../lib/tenants.mjs';

// For every tenant: the homepage, a catalog search and one work page return
// 200 and show no literal false or nil in the page chrome.
for (const tenant of tenants()) {
  test.describe(tenant, () => {
    test('homepage', async ({ page }) => {
      const response = await page.goto(`${tenant}/`);
      expect(response.status()).toBe(200);
      expect(await literalsInChrome(page)).toEqual([]);
    });

    test('catalog search', async ({ page }) => {
      const response = await page.goto(`${tenant}/catalog?q=&search_field=all_fields`);
      expect(response.status()).toBe(200);
      await expect(page.locator('#documents, .no-results, #search-results').first()).toBeVisible();
      expect(await literalsInChrome(page)).toEqual([]);
    });

    test('a work page', async ({ page }) => {
      await page.goto(`${tenant}/catalog?q=&search_field=all_fields`);
      const link = page.locator('#documents a[href*="/concern/"]').first();
      test.skip(await link.count() === 0, 'this tenant has no public works');

      const href = await link.getAttribute('href');
      const response = await page.goto(new URL(href, tenant).toString());
      expect(response.status()).toBe(200);
      await expect(page.locator('h1, h2').first()).toBeVisible();
      expect(await literalsInChrome(page)).toEqual([]);
    });
  });
}
