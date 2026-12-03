// Reads which characters a font file covers, from its own `cmap` table.
// Understands plain TrueType/OpenType (.ttf) and WOFF2 (.woff2), whose tables
// are Brotli-compressed; Node can decompress those itself.
import { readFileSync } from 'node:fs';
import { brotliDecompressSync } from 'node:zlib';

/** The table tags WOFF2 stores as a number instead of four letters. */
const knownTags = [
  'cmap', 'head', 'hhea', 'hmtx', 'maxp', 'name', 'OS/2', 'post', 'cvt ',
  'fpgm', 'glyf', 'loca', 'prep', 'CFF ', 'VORG', 'EBDT', 'EBLC', 'gasp',
  'hdmx', 'kern', 'LTSH', 'PCLT', 'VDMX', 'vhea', 'vmtx', 'BASE', 'GDEF',
  'GPOS', 'GSUB', 'EBSC', 'JSTF', 'MATH', 'CBDT', 'CBLC', 'COLR', 'CPAL',
  'SVG ', 'sbix', 'acnt', 'avar', 'bdat', 'bloc', 'bsln', 'cvar', 'fdsc',
  'feat', 'fmtx', 'fvar', 'gvar', 'hsty', 'just', 'lcar', 'mort', 'morx',
  'opbd', 'prop', 'trak', 'Zapf', 'Silf', 'Glat', 'Gloc', 'Feat', 'Sill',
];

function woff2Cmap(buf) {
  const numTables = buf.readUInt16BE(12);
  const compressedSize = buf.readUInt32BE(20);
  let at = 48;
  const base128 = () => {
    let value = 0;
    for (let i = 0; i < 5; i++) {
      const b = buf[at++];
      value = value * 128 + (b & 0x7f);
      if (!(b & 0x80)) return value;
    }
    throw new Error('bad UIntBase128');
  };
  const tables = [];
  for (let i = 0; i < numTables; i++) {
    const flags = buf[at++];
    const index = flags & 0x3f;
    let tag;
    if (index === 0x3f) {
      tag = buf.toString('latin1', at, at + 4);
      at += 4;
    } else {
      tag = knownTags[index];
    }
    const version = flags >> 6;
    const length = base128();
    // glyf and loca are transformed unless the version is 3; every other
    // table is transformed only when its version is not 0.
    const transformed = tag === 'glyf' || tag === 'loca' ? version !== 3 : version !== 0;
    tables.push({ tag, size: transformed ? base128() : length });
  }
  const data = brotliDecompressSync(buf.subarray(at, at + compressedSize));
  let offset = 0;
  for (const { tag, size } of tables) {
    if (tag === 'cmap') return data.subarray(offset, offset + size);
    offset += size;
  }
  throw new Error('no cmap table');
}

function sfntCmap(buf) {
  const numTables = buf.readUInt16BE(4);
  for (let i = 0; i < numTables; i++) {
    const at = 12 + i * 16;
    if (buf.toString('latin1', at, at + 4) !== 'cmap') continue;
    const offset = buf.readUInt32BE(at + 8);
    return buf.subarray(offset, offset + buf.readUInt32BE(at + 12));
  }
  throw new Error('no cmap table');
}

function readFormat4(t, add) {
  const segs = t.readUInt16BE(6) / 2;
  const ends = 14;
  const starts = ends + segs * 2 + 2;
  const deltas = starts + segs * 2;
  const offsets = deltas + segs * 2;
  for (let s = 0; s < segs; s++) {
    const end = t.readUInt16BE(ends + s * 2);
    const start = t.readUInt16BE(starts + s * 2);
    const delta = t.readUInt16BE(deltas + s * 2);
    const rangeAt = offsets + s * 2;
    const range = t.readUInt16BE(rangeAt);
    for (let c = start; c <= end && c !== 0xffff; c++) {
      let glyph;
      if (range === 0) {
        glyph = (c + delta) & 0xffff;
      } else {
        const g = t.readUInt16BE(rangeAt + range + (c - start) * 2);
        glyph = g === 0 ? 0 : (g + delta) & 0xffff;
      }
      if (glyph !== 0) add(c);
    }
  }
}

function readFormat12(t, add) {
  const groups = t.readUInt32BE(12);
  for (let g = 0; g < groups; g++) {
    const start = t.readUInt32BE(16 + g * 12);
    const end = t.readUInt32BE(20 + g * 12);
    const glyph = t.readUInt32BE(24 + g * 12);
    for (let c = start; c <= end; c++) if (glyph + (c - start) !== 0) add(c);
  }
}

/** The set of code points the font file at [path] has a glyph for. */
export function coverage(path) {
  const buf = readFileSync(path);
  const cmap = buf.toString('latin1', 0, 4) === 'wOF2' ? woff2Cmap(buf) : sfntCmap(buf);
  const covered = new Set();
  const add = (c) => covered.add(c);
  const numTables = cmap.readUInt16BE(2);
  for (let i = 0; i < numTables; i++) {
    const platform = cmap.readUInt16BE(4 + i * 8);
    const encoding = cmap.readUInt16BE(6 + i * 8);
    const unicode = platform === 0 || (platform === 3 && (encoding === 1 || encoding === 10));
    if (!unicode) continue;
    const table = cmap.subarray(cmap.readUInt32BE(8 + i * 8));
    const format = table.readUInt16BE(0);
    if (format === 4) readFormat4(table, add);
    if (format === 12) readFormat12(table, add);
  }
  return covered;
}

/** The Unicode blocks of the Arabic script. */
const arabicBlocks = [
  [0x0600, 0x06ff], [0x0750, 0x077f], [0x0870, 0x08ff], [0xfb50, 0xfdff],
  [0xfe70, 0xfeff],
];

/** The Arabic-script characters the font [fallback] has and [main] lacks, as
 * [first, last] ranges. */
export function arabicOnlyIn(fallback, main) {
  const ranges = [];
  for (const [from, to] of arabicBlocks) {
    for (let c = from; c <= to; c++) {
      if (!fallback.has(c) || main.has(c)) continue;
      const last = ranges.at(-1);
      if (last && last[1] === c - 1) last[1] = c;
      else ranges.push([c, c]);
    }
  }
  return ranges;
}

/** The Dart file that lists those ranges for the app. */
export function arabicRangesDart(ranges) {
  const hex = (c) => `0x${c.toString(16).toUpperCase().padStart(4, '0')}`;
  return [
    '// Generated by e2e/gen_arabic_ranges.mjs. Do not edit.',
    '//',
    '// The Arabic-script characters Noto Sans Arabic has and Rubik lacks (Kurdish',
    '// letters, for example): first and last character of each range.',
    '// e2e/tests/fonts.spec.js checks this list against the fonts themselves.',
    'const List<(int, int)> arabicFallbackRanges = [',
    ...ranges.map(([a, b]) => `  (${hex(a)}, ${hex(b)}),`),
    '];',
    '',
  ].join('\n');
}
