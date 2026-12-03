// Writes app/lib/platform/arabic_fallback_ranges.dart from the fonts' own
// character tables. Run after changing a font:  node gen_arabic_ranges.mjs
import { readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { arabicOnlyIn, arabicRangesDart, coverage } from './support/fonts.mjs';

const app = fileURLToPath(new URL('../app/', import.meta.url));
const dir = join(app, 'web/fonts/fallback/notosansarabic');
const font = readdirSync(dir, { recursive: true }).map(String).find((f) => f.endsWith('.woff2'));
const ranges = arabicOnlyIn(coverage(join(dir, font)), coverage(join(app, 'assets/fonts/Rubik-wght.ttf')));
const out = join(app, 'lib/platform/arabic_fallback_ranges.dart');
writeFileSync(out, arabicRangesDart(ranges));
console.log(`wrote ${out}: ${ranges.length} ranges`);
