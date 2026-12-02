// Lists what changed between two page-text snapshots (scripts/snapshot-text.mjs)
// as Markdown, appended to the GitHub job summary when there is one. It only
// reports: data changes make the diff noisy, but it still catches text and
// label regressions no test asserts, such as a lost locale override renaming
// the tab title (notch8/palni_palci_knapsack#788). It always exits 0.
//
//   node scripts/diff-text.mjs snapshots/before snapshots/after
import fs from 'node:fs';
import path from 'node:path';

const [beforeDir, afterDir] = process.argv.slice(2);
if (!beforeDir || !afterDir) {
  console.error('Usage: node scripts/diff-text.mjs <before directory> <after directory>');
  process.exit(0);
}

const read = (dir, file) => {
  const full = path.join(dir, file);
  return fs.existsSync(full) ? fs.readFileSync(full, 'utf8').split('\n').map((line) => line.trimEnd()) : null;
};
const listing = (dir) => (fs.existsSync(dir) ? fs.readdirSync(dir).filter((file) => file.endsWith('.txt')) : []);

// Lines only in one side, keeping order. Page text reflows, so a line diff
// that ignores position is easier to read than a positional one.
const onlyIn = (lines, other) => {
  const remaining = new Map();
  other.forEach((line) => remaining.set(line, (remaining.get(line) || 0) + 1));
  return lines.filter((line) => {
    const count = remaining.get(line) || 0;
    if (count > 0) { remaining.set(line, count - 1); return false; }
    return line.trim() !== '';
  });
};

const sections = [];
for (const file of [...new Set([...listing(beforeDir), ...listing(afterDir)])].sort()) {
  const before = read(beforeDir, file);
  const after = read(afterDir, file);
  if (!before || !after) {
    sections.push(`### ${file}\n\n${before ? 'Missing after the deploy.' : 'New after the deploy.'}\n`);
    continue;
  }
  const removed = onlyIn(before, after);
  const added = onlyIn(after, before);
  if (removed.length === 0 && added.length === 0) continue;

  const limit = 40;
  const body = [...removed.slice(0, limit).map((line) => `- ${line}`), ...added.slice(0, limit).map((line) => `+ ${line}`)];
  const more = removed.length + added.length - body.length;
  sections.push(`### ${file}\n\n\`\`\`diff\n${body.join('\n')}\n\`\`\`${more > 0 ? `\n\n…and ${more} more changed lines.` : ''}\n`);
}

const summary = [
  '## Page text changes',
  '',
  sections.length === 0
    ? 'No visible text changed on the snapshot pages.'
    : `${sections.length} page(s) changed. Data changes show up here too; look for labels, titles and headings.\n\n${sections.join('\n')}`,
  '',
].join('\n');

console.log(summary);
if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary);
