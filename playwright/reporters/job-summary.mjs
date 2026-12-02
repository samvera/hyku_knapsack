// Writes pass/fail per test to the GitHub job summary.
import fs from 'node:fs';

export default class JobSummaryReporter {
  constructor() {
    this.results = [];
  }

  onTestEnd(test, result) {
    const [, tenant] = test.titlePath();
    this.results.push({ tenant, title: test.title, status: result.status, error: result.error?.message?.split('\n')[0] });
  }

  onEnd(result) {
    if (!process.env.GITHUB_STEP_SUMMARY) return;

    const icon = { passed: '✅', failed: '❌', timedOut: '❌', skipped: '⏭️', interrupted: '⚠️' };
    const rows = this.results.map(({ tenant, title, status, error }) => `| ${tenant} | ${title} | ${icon[status] || status} ${error ? error.replace(/\|/g, '\\|') : ''} |`);
    const failed = this.results.filter(({ status }) => status === 'failed' || status === 'timedOut').length;
    fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, [
      `## Smoke: ${result.status === 'passed' ? 'passed' : `${failed} failed`}`,
      '',
      '| Tenant | Check | Result |',
      '| --- | --- | --- |',
      ...rows,
      '',
      failed ? 'Screenshots and traces of the failures are in the `playwright-report` artifact.\n' : '',
    ].join('\n'));
  }
}
