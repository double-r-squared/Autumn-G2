// Build a beta .ehpk with synthetic demo fixtures included.
// Release builds strip build/web/dev; beta testers need the safe synthetic
// fixtures (never web/dev/reference) so canned mode works out of the box.
import { execFileSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { join } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const webDev = join(root, 'web/dev');
const buildDev = join(root, 'build/web/dev');
const webWidget = join(root, 'web/widget');
const buildWidget = join(root, 'build/web/widget');
const out = join(root, 'autumn-g2.ehpk');

execFileSync('flutter', ['build', 'web', '--release'], { cwd: root, stdio: 'inherit' });
rmSync(buildDev, { recursive: true, force: true });
mkdirSync(buildDev, { recursive: true });
if (existsSync(webDev)) {
  for (const entry of readdirSync(webDev, { withFileTypes: true })) {
    if (!entry.isFile() || entry.name.startsWith('.')) continue;
    if (!/\.(json|png)$/.test(entry.name)) continue;
    cpSync(join(webDev, entry.name), join(buildDev, entry.name));
  }
}
if (existsSync(webWidget)) {
  rmSync(buildWidget, { recursive: true, force: true });
  mkdirSync(buildWidget, { recursive: true });
  cpSync(webWidget, buildWidget, { recursive: true });
}
execFileSync(
  'evenhub',
  ['pack', 'app.json', 'build/web', '--sdk-ver', '0.0.16', '-o', out],
  { cwd: root, stdio: 'inherit' },
);
