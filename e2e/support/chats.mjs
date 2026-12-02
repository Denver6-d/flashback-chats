// Synthetic WhatsApp chats for the end-to-end tests. Everything here is
// invented; no real export is ever used (docs/plan.md, section 1).
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const NNBSP = ' ';

/** Android, English export header: `3/14/26, 9:05 pm - `. */
function header(date, minutes) {
  const h24 = Math.floor(minutes / 60) % 24;
  const m = minutes % 60;
  const ampm = h24 < 12 ? 'am' : 'pm';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  const yy = String(date.getUTCFullYear()).slice(-2);
  return `${date.getUTCMonth() + 1}/${date.getUTCDate()}/${yy}, ` +
    `${h12}:${String(m).padStart(2, '0')}${NNBSP}${ampm} - `;
}

const plain = [
  'good morning', 'how was your day', 'on my way', 'see you later',
  'did you eat', 'ok', 'haha true', 'sounds good', 'call me later',
  'I am home', 'tomorrow then', 'what time', 'lol', 'sure',
];

/**
 * A two-person chat with [messages] messages, about [perDay] a day, between
 * "Sara Test" and "Omar Test". With [emoji], names and texts carry emoji
 * from many Unicode blocks (for the font test).
 */
export function syntheticChat({ messages = 1000, perDay = 100, emoji = false } = {}) {
  const sara = emoji ? 'Sara 🌸💞' : 'Sara Test';
  const omar = emoji ? 'Omar 🥷🏻😂' : 'Omar Test';
  const emojiTexts = [
    'هههههه 😂😂', 'صباح الخير ☀️🌹', 'تمام 👍🏽', 'وصلت 🚗💨', 'حبيبي ❤️‍🔥',
    'lol 🤣', 'party 🎉🥳🎂', 'cat 🐱🐈‍⬛', 'flags 🇸🇦🇮🇶', 'food 🍕🍣🥙',
    'weather ⛈️🌈', 'family 👨‍👩‍👧‍👦', 'hands 🙏🏻👏🏾', 'stars ✨⭐', 'خخخخ 😭',
  ];
  const lines = [];
  const start = Date.UTC(2023, 0, 1);
  let sender = 0;
  for (let i = 0; i < messages; i++) {
    const day = Math.floor(i / perDay);
    const date = new Date(start + day * 86400000);
    const minutes = 8 * 60 + Math.floor(((i % perDay) * 14 * 60) / perDay);
    // Mostly alternating, sometimes a run of two.
    if (i % 7 !== 3) sender = 1 - sender;
    const name = sender === 0 ? sara : omar;
    const pool = emoji ? emojiTexts : plain;
    const text = i % 50 === 25 ? '<Media omitted>' : `${pool[i % pool.length]} ${i}`;
    lines.push(header(date, minutes) + name + ': ' + text);
  }
  return lines.join('\n') + '\n';
}

/** Writes [text] to a new temporary folder and returns the file's path. */
export function writeChat(text, name = 'WhatsApp Chat with Omar Test.txt') {
  const dir = mkdtempSync(join(tmpdir(), 'flashback-e2e-'));
  const path = join(dir, name);
  writeFileSync(path, text, 'utf8');
  return path;
}

// --- zip ---------------------------------------------------------------------

const crcTable = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

function crc32(bytes) {
  let c = 0xFFFFFFFF;
  for (const b of bytes) c = crcTable[(c ^ b) & 0xFF] ^ (c >>> 8);
  return (c ^ 0xFFFFFFFF) >>> 0;
}

/** A zip with stored (uncompressed) entries: [{name, data: Buffer}]. Enough
 * for the tests; real exports use deflate, which the core tests cover. */
export function storedZip(entries) {
  const parts = [];
  const central = [];
  let offset = 0;
  for (const { name, data } of entries) {
    const nameBytes = Buffer.from(name, 'utf8');
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x0800, 6); // UTF-8 names
    local.writeUInt16LE(0, 8); // stored
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(nameBytes.length, 26);
    parts.push(local, nameBytes, data);
    const dir = Buffer.alloc(46);
    dir.writeUInt32LE(0x02014b50, 0);
    dir.writeUInt16LE(20, 4);
    dir.writeUInt16LE(20, 6);
    dir.writeUInt16LE(0x0800, 8);
    dir.writeUInt32LE(crc, 16);
    dir.writeUInt32LE(data.length, 20);
    dir.writeUInt32LE(data.length, 24);
    dir.writeUInt16LE(nameBytes.length, 28);
    dir.writeUInt32LE(offset, 42);
    central.push(dir, nameBytes);
    offset += 30 + nameBytes.length + data.length;
  }
  const centralBytes = Buffer.concat(central);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(centralBytes.length, 12);
  end.writeUInt32LE(offset, 16);
  return Buffer.concat([...parts, centralBytes, end]);
}

/** A three-person chat: the app must reject it as a group. */
export function groupChat() {
  const lines = [];
  for (let d = 1; d <= 3; d++) {
    for (const name of ['Sara Test', 'Omar Test', 'Khalid Test']) {
      lines.push(`4/${d}/26, 9:00${NNBSP}am - ${name}: hello everyone`);
      lines.push(`4/${d}/26, 9:05${NNBSP}am - ${name}: how are you`);
    }
  }
  return lines.join('\n') + '\n';
}
