// SYNTHETIC Instagram exports for the end-to-end tests, in the shape of
// docs/instagram-formats.md. Everything here is invented; no real export is
// ever used (docs/plan.md, section 1).
import { closeSync, mkdtempSync, openSync, writeFileSync, writeSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { crc32, deflateRawSync } from 'node:zlib';

export const inbox = 'your_instagram_activity/messages/inbox';

/** Instagram's encoding: each UTF-8 byte becomes one character. */
const moji = (s) => Buffer.from(s, 'utf8').toString('latin1');

/** JSON as Instagram writes it: every character above ASCII as \u00XX. */
const escapeJson = (value) => JSON.stringify(value).replace(/[\u0080-￿]/g,
  (c) => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0'));

export function message(sender, time, content, extra = {}) {
  return {
    sender_name: moji(sender),
    timestamp_ms: time,
    ...(content === undefined ? {} : { content: moji(content) }),
    ...extra,
    is_geoblocked_for_viewer: false,
    is_unsent_image_by_messenger_kid_parent: false,
  };
}

export const reel = (id) => ({ share: { link: `https://www.instagram.com/reel/${id}/` } });

/** A thread file; [messages] are given oldest first, written newest first. */
export function threadFile(people, messages, title = people[0]) {
  return Buffer.from(escapeJson({
    participants: people.map((name) => ({ name: moji(name) })),
    messages: [...messages].reverse(),
    title: moji(title),
    is_still_participant: true,
    thread_path: 'inbox/example',
    magic_words: null,
  }), 'ascii');
}

/** The files of a long thread: 10,000 messages each, message_1 the newest. */
export function threadFiles(people, messages, perFile = 10_000) {
  const files = [];
  for (let end = messages.length; end > 0; end -= perFile) {
    files.push(threadFile(people, messages.slice(Math.max(0, end - perFile), end)));
  }
  return files;
}

/** Bytes that do not compress, so that a zip with them is large. */
export function noise(length, seed = 7) {
  const b = Buffer.alloc(length);
  let x = seed;
  for (let i = 0; i < length; i++) {
    x = (x * 1103515245 + 12345) & 0x7fffffff;
    b[i] = (x >> 16) & 0xff;
  }
  return b;
}

/** What every export also contains and the app must never open. */
export const otherFiles = () => [
  { name: 'personal_information/personal_information.json', data: Buffer.from('{"private":true}') },
  { name: 'media/posts/1.jpg', data: noise(400_000), stored: true },
  { name: 'your_instagram_activity/messages/ai_conversations.json', data: Buffer.from('{}') },
  {
    name: 'your_instagram_activity/messages/message_requests/stranger_1/message_1.json',
    data: threadFile(['Stranger', 'Omar'], [message('Stranger', 1, 'hello')]),
  },
];

function localHeader(name, method, crc, packed, size) {
  const h = Buffer.alloc(30);
  h.writeUInt32LE(0x04034b50, 0);
  h.writeUInt16LE(20, 4);
  h.writeUInt16LE(0x0800, 6);
  h.writeUInt16LE(method, 8);
  h.writeUInt32LE(crc, 14);
  h.writeUInt32LE(packed, 18);
  h.writeUInt32LE(size, 22);
  h.writeUInt16LE(name.length, 26);
  return Buffer.concat([h, name]);
}

function centralHeader(name, method, crc, packed, size, offset) {
  const h = Buffer.alloc(46);
  h.writeUInt32LE(0x02014b50, 0);
  h.writeUInt16LE(20, 4);
  h.writeUInt16LE(20, 6);
  h.writeUInt16LE(0x0800, 8);
  h.writeUInt16LE(method, 10);
  h.writeUInt32LE(crc, 16);
  h.writeUInt32LE(packed, 20);
  h.writeUInt32LE(size, 24);
  h.writeUInt16LE(name.length, 28);
  h.writeUInt32LE(offset, 42);
  return Buffer.concat([h, name]);
}

/**
 * Writes a zip and returns its path. Entries: {name, data, stored?}, or
 * {name, hole: bytes} for a huge stored entry that is never written: the file
 * has a hole there, so a 600 MB zip takes no time and little disk.
 */
export function writeZip(fileName, entries) {
  const path = join(mkdtempSync(join(tmpdir(), 'flashback-ig-')), fileName);
  const fd = openSync(path, 'w');
  let at = 0;
  const put = (buffer) => { writeSync(fd, buffer, 0, buffer.length, at); at += buffer.length; };
  const central = [];
  for (const entry of entries) {
    const name = Buffer.from(entry.name, 'utf8');
    const offset = at;
    if (entry.hole) {
      put(localHeader(name, 0, 0, entry.hole, entry.hole));
      at += entry.hole;
      central.push(centralHeader(name, 0, 0, entry.hole, entry.hole, offset));
      continue;
    }
    const method = entry.stored ? 0 : 8;
    const packed = entry.stored ? entry.data : deflateRawSync(entry.data);
    const crc = crc32(entry.data);
    put(localHeader(name, method, crc, packed.length, entry.data.length));
    put(packed);
    central.push(centralHeader(name, method, crc, packed.length, entry.data.length, offset));
  }
  const directory = Buffer.concat(central);
  const directoryAt = at;
  put(directory);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(directory.length, 12);
  end.writeUInt32LE(directoryAt, 16);
  put(end);
  closeSync(fd);
  return path;
}

export const sara = 'سارة 🌸';
export const omar = 'Omar 🥷🏻';

const texts = [
  'صباح الخير ☀️', 'ههههه 😂', 'تمام 👍🏽', 'وينك؟', '😭😭😭', 'good night',
  'lol', 'شوف https://example.com/a?b=c', 'حبيبي ❤️‍🔥', 'flags 🇮🇶🇸🇦',
];

/**
 * A long chat between Sara and Omar: ten messages a day, three minutes apart.
 * Every 20th message is a reel, every 33rd a voice note, every 50th a
 * reaction (not counted). [mark] is added to every typed text.
 */
export function longChat(count, mark = '') {
  const start = Date.UTC(2026, 0, 5, 9, 0);
  const messages = [];
  const expected = { total: 0, reels: 0 };
  for (let i = 0; i < count; i++) {
    const time = start + Math.floor(i / 10) * 86_400_000 + (i % 10) * 180_000;
    const sender = i % 2 === 0 ? sara : omar;
    if (i % 50 === 49) {
      messages.push(message(sender, time, 'Reacted 😂 to your message '));
      continue;
    }
    expected.total++;
    if (i % 20 === 3) {
      expected.reels++;
      messages.push(message(sender, time, 'لقد أرسلتَ مرفقًا.', reel(`SYNTH${i}`)));
    } else if (i % 33 === 5) {
      messages.push(message(sender, time, undefined,
        { audio_files: [{ uri: `${inbox}/sara_1/audio/${i}.mp4` }] }));
    } else {
      messages.push(message(sender, time, `${texts[i % texts.length]} ${mark}`.trim()));
    }
  }
  return { messages, expected };
}

/**
 * [messages] with Meta AI called into the chat every 25 messages: it answers
 * a second later, and once on a day of its own.
 */
export function withMetaAi(messages) {
  const out = [];
  messages.forEach((m, i) => {
    out.push(m);
    if (i % 25 === 12) {
      out.push(message('Meta AI', m.timestamp_ms + 1000, 'حبيبي، كيف أساعدك؟ 😂'));
      out.push(message('Meta AI', m.timestamp_ms + 2000, undefined, reel(`META${i}`)));
    }
  });
  const last = messages.at(-1).timestamp_ms;
  out.push(message('Meta AI', last + 3 * 86_400_000, 'bye'));
  return out;
}

/** The other conversations of an export: a person, a group, a deleted account. */
export const otherChats = () => [
  {
    name: `${inbox}/khalid_2/message_1.json`,
    data: threadFile(['Khalid Example', omar], Array.from({ length: 60 }, (_, i) =>
      message(i % 2 ? omar : 'Khalid Example', 1_767_600_000_000 + i * 60_000, `hello ${i}`))),
  },
  {
    name: `${inbox}/group_3/message_1.json`,
    data: threadFile(['ليلى', 'Khalid Example', omar], Array.from({ length: 30 }, (_, i) =>
      message(i % 2 ? omar : 'ليلى', 1_767_600_000_000 + i * 60_000, 'hi')), 'شلة الجامعة'),
  },
  {
    name: `${inbox}/deleted_4/message_1.json`,
    data: threadFile(['Instagram User', omar], Array.from({ length: 6 }, (_, i) =>
      message(i % 2 ? omar : 'Instagram User', 1_767_600_000_000 + i * 60_000, 'x'))),
  },
];

/** An export in two parts: the long chat's middle file is in the second. */
export function twoParts(mark = '') {
  const { messages, expected } = longChat(1500, mark);
  const files = threadFiles([sara, omar], messages, 500);
  const [chat1, chat2, chat3] = files.map((data, i) => ({
    name: `${inbox}/sara_1/message_${i + 1}.json`, data,
  }));
  const photo = { name: `${inbox}/sara_1/photos/1.jpg`, data: noise(500_000, 9), stored: true };
  return {
    expected,
    paths: [
      writeZip('instagram-example-1.zip', [...otherFiles(), chat1, photo, chat3]),
      writeZip('instagram-example-2.zip', [chat2, ...otherChats(),
        { name: 'media/reels/1.mp4', data: noise(600_000, 5), stored: true }]),
    ],
  };
}

export function writeText(fileName, text) {
  const path = join(mkdtempSync(join(tmpdir(), 'flashback-ig-')), fileName);
  writeFileSync(path, text);
  return path;
}
