import 'dart:typed_data';

import '../io/byte_source.dart';
import '../io/chunked_utf8_lines.dart';
import '../model/chat_meta.dart';
import '../model/errors.dart';
import 'wa_header.dart';

/// Everything the first pass learns about one export. The second pass
/// ([parseWhatsAppText]) uses it to read the file deterministically.
class WaFormat {
  WaFormat({
    required this.style,
    required this.dateOrder,
    required this.dateOrderAmbiguous,
    required this.accept,
    required this.participants,
    required this.manySenders,
    required this.demotedHeaders,
    required this.pastedLines,
    required this.hasSeconds,
    required this.twelveHour,
    required this.arabicDigits,
  });

  final WaStyle style;
  final DateOrder dateOrder;

  /// Day and month could not be told apart; [dateOrder] is the default for
  /// this style and the UI should ask the user.
  final bool dateOrderAmbiguous;

  /// One byte per header-looking line, in file order: 1 = a real header,
  /// 0 = message text that only looks like a header.
  final Uint8List accept;

  /// Sender names, byte-exact, in order of first appearance. At most two
  /// unless [manySenders] is set.
  final List<String> participants;

  /// Three or more people write in this chat: it is a group.
  final bool manySenders;

  final int demotedHeaders;

  /// Lines from a third person that is not established (fewer than
  /// [minGroupMemberMessages] messages, or all on one day). They are kept as
  /// text of the previous message, like any pasted chat log. Included in
  /// [demotedHeaders].
  final int pastedLines;
  final bool hasSeconds;
  final bool twelveHour;
  final bool arabicDigits;
}

const double _dayMs = 86400000.0;

/// A third sender makes the chat a group only when established: at least this
/// many messages…
const int minGroupMemberMessages = 5;

/// …on at least this many different days. Anything less is treated as a
/// pasted block from another chat.
const int minGroupMemberDays = 2;

/// WhatsApp did not exist before 2009: an earlier first message means the
/// dates are in another calendar (for example Hijri 1448).
const int firstWhatsAppYear = 2009;

/// The result of [WaCandidates.decide]: the format, plus the timestamp of
/// every header-looking line (NaN where it is not a valid header).
class WaDecision {
  WaDecision(this.format, this.times);
  final WaFormat format;
  final Float64List times;
}

/// Collects every header-looking line of a file ("candidates"), then decides
/// the header style, the date order, which candidates are real headers, and
/// who the senders are.
class WaCandidates {
  final _c1 = <int>[], _c2 = <int>[], _c3 = <int>[];
  final _sod = <int>[]; // second of day
  final _bits = <int>[]; // see _bit* below
  final _snd = <int>[]; // sender id or -1
  final _senderIds = <String, int>{};
  final _senderNames = <String>[];

  /// Number of candidates added so far.
  int get count => _c1.length;

  /// Number of distinct sender names seen so far.
  int get senderCount => _senderNames.length;

  /// After [add]: where the message body starts in the line (after `": "`),
  /// or the start of the rest when the line has no sender.
  int bodyStart = 0;

  /// Records the header [h] just matched on [line]. Returns the sender id
  /// (in order of first appearance), or -1 when the line has no sender.
  /// The sender is the text before the FIRST `": "`, byte-exact.
  int add(WaHeader h, String line) {
    _c1.add(h.c1);
    _c2.add(h.c2);
    _c3.add(h.c3);
    _sod.add(h.secondOfDay);
    _bits.add(
      (h.style == WaStyle.iphone ? _bitIphone : 0) |
          (h.c1Digits == 4 ? _bitC1Year : 0) |
          (h.c3Digits == 4 ? _bitC3Four : 0) |
          (h.c1Digits << _shiftC1Digits) |
          (h.c3Digits << _shiftC3Digits) |
          (h.arabicDigits ? _bitArabic : 0) |
          (h.hasSeconds ? _bitSeconds : 0) |
          (h.twelveHour ? _bitTwelve : 0),
    );
    final rest = h.restStart;
    // Fast path: one of the first few known names, without allocating.
    // Names never contain ": ", so a match here is the first ": " of the line.
    final known = _senderNames.length < 4 ? _senderNames.length : 4;
    for (var id = 0; id < known; id++) {
      final name = _senderNames[id];
      final end = rest + name.length;
      if (line.startsWith(name, rest) && line.startsWith(': ', end)) {
        bodyStart = end + 2;
        _snd.add(id);
        return id;
      }
    }
    final i = line.indexOf(': ', rest);
    if (i <= rest) {
      bodyStart = rest;
      _snd.add(-1);
      return -1;
    }
    final name = line.substring(rest, i);
    var id = _senderIds[name];
    if (id == null) {
      id = _senderNames.length;
      _senderIds[name] = id;
      _senderNames.add(name);
    }
    bodyStart = i + 2;
    _snd.add(id);
    return id;
  }

  /// Decides the format from everything collected.
  ///
  /// Throws [FlashbackException] with `notWhatsApp` or `nonGregorianCalendar`.
  WaDecision decide({DateOrder? dateOrder, DateTime? now}) {
    final c1 = _c1, c2 = _c2, c3 = _c3, sod = _sod, bits = _bits, snd = _snd;
    final senderNames = _senderNames;
    final n = c1.length;
    if (n == 0) {
      throw const FlashbackException(FlashbackErrorCode.notWhatsApp);
    }
    final accept = Uint8List(n);

    // 1. Style: the majority wins; the other style is message text.
    var iphone = 0;
    for (var k = 0; k < n; k++) {
      if (bits[k] & _bitIphone != 0) iphone++;
    }
    final style = iphone * 2 > n ? WaStyle.iphone : WaStyle.android;
    final styleBit = style == WaStyle.iphone ? _bitIphone : 0;
    var inStyle = 0, arabic = 0, year4 = 0, seconds = 0, twelve = 0, c1Year = 0;
    for (var k = 0; k < n; k++) {
      if (bits[k] & _bitIphone != styleBit) continue;
      inStyle++;
      final b = bits[k];
      if (b & _bitArabic != 0) arabic++;
      if (b & _bitC3Four != 0) year4++;
      if (b & _bitSeconds != 0) seconds++;
      if (b & _bitTwelve != 0) twelve++;
      if (b & _bitC1Year != 0) c1Year++;
    }

    double ts(DateOrder order, int k) => waTimestamp(
      order,
      c1[k],
      c2[k],
      c3[k],
      (bits[k] >> _shiftC1Digits) & 7,
      (bits[k] >> _shiftC3Digits) & 7,
      sod[k],
    );

    // 2. Date order (plan 6.3 step 4).
    var order = dateOrder;
    var ambiguous = false;
    if (order == null) {
      if (c1Year * 2 > inStyle) {
        order = DateOrder.yearMonthDay;
      } else {
        var onlyDay = 0, onlyMonth = 0;
        for (var k = 0; k < n; k++) {
          if (bits[k] & _bitIphone != styleBit) continue;
          if (c1[k] > 12 && c1[k] <= 31 && c2[k] <= 12) onlyDay++;
          if (c2[k] > 12 && c2[k] <= 31 && c1[k] <= 12) onlyMonth++;
        }
        if (onlyDay > 0 || onlyMonth > 0) {
          order = onlyDay >= onlyMonth
              ? DateOrder.dayMonthYear
              : DateOrder.monthDayYear;
        } else {
          final dm = _score(DateOrder.dayMonthYear, n, bits, styleBit, ts);
          final md = _score(DateOrder.monthDayYear, n, bits, styleBit, ts);
          if (dm.jumps != md.jumps) {
            order = dm.jumps < md.jumps
                ? DateOrder.dayMonthYear
                : DateOrder.monthDayYear;
          } else if (dm.span != md.span) {
            order = dm.span < md.span
                ? DateOrder.dayMonthYear
                : DateOrder.monthDayYear;
          } else {
            // Verified defaults: Android in Arabic (Arabic-Indic digits and a
            // 4-digit year) is day-first; Android English and iPhone are
            // month-first.
            ambiguous = true;
            final androidArabic =
                style == WaStyle.android &&
                arabic * 2 > inStyle &&
                year4 * 2 > inStyle;
            order = androidArabic
                ? DateOrder.dayMonthYear
                : DateOrder.monthDayYear;
          }
        }
      }
    }

    // 3. Timestamps; a date that is invalid in the chosen order is not a header.
    final t = Float64List(n);
    final idx = <int>[]; // candidates still in play
    for (var k = 0; k < n; k++) {
      if (bits[k] & _bitIphone != styleBit) {
        t[k] = double.nan;
        continue;
      }
      final v = ts(order, k);
      t[k] = v;
      if (!v.isNaN) idx.add(k);
    }
    if (idx.isEmpty) {
      throw const FlashbackException(FlashbackErrorCode.notWhatsApp);
    }

    // 4. Fake headers (pasted chat logs). The real messages form the longest
    //    non-decreasing chain of timestamps; anything more than a day outside
    //    its neighbours on that chain is message text.
    final inChain = _longestNonDecreasing(t, idx);
    final m = idx.length;
    final nextChainT = Float64List(m);
    var next = double.infinity;
    for (var j = m - 1; j >= 0; j--) {
      nextChainT[j] = next;
      if (inChain[j] != 0) next = t[idx[j]];
    }
    var prev = double.negativeInfinity;
    double? firstChainT;
    for (var j = 0; j < m; j++) {
      final k = idx[j];
      if (inChain[j] != 0) {
        accept[k] = 1;
        prev = t[k];
        firstChainT ??= t[k];
      } else if (t[k] >= prev - _dayMs && t[k] <= nextChainT[j] + _dayMs) {
        accept[k] = 1;
      }
    }

    // 5. Calendar sanity: WhatsApp did not exist before 2009, and an export
    //    cannot start more than a year in the future.
    final wall = now ?? DateTime.now();
    final nowMs = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
    ).millisecondsSinceEpoch.toDouble();
    final earliest =
        DateTime.utc(firstWhatsAppYear).millisecondsSinceEpoch.toDouble();
    if (firstChainT! < earliest || firstChainT > nowMs + 400 * _dayMs) {
      throw const FlashbackException(FlashbackErrorCode.nonGregorianCalendar);
    }

    // 6. Senders. The two people active on the most days (then with the most
    //    messages) are the chat. Any further name makes it a group only when
    //    that person is established: at least five messages on at least two
    //    different days. Otherwise their lines are a pasted block and stay
    //    text of the previous message. (Group system lines are checked by the
    //    parser.)
    final counts = List<int>.filled(senderNames.length, 0);
    final firstSeen = List<int>.filled(senderNames.length, -1);
    final days = List<Set<int>>.generate(senderNames.length, (_) => <int>{});
    for (var k = 0; k < n; k++) {
      if (accept[k] == 0 || snd[k] < 0) continue;
      counts[snd[k]]++;
      if (firstSeen[snd[k]] < 0) firstSeen[snd[k]] = k;
      days[snd[k]].add((t[k] / _dayMs).floor());
    }
    final present = <int>[
      for (var s = 0; s < counts.length; s++)
        if (counts[s] > 0) s,
    ]..sort((a, b) => firstSeen[a].compareTo(firstSeen[b]));
    var manySenders = false;
    var kept = present;
    var pasted = 0;
    if (present.length > 2) {
      final byCount = [...present]
        ..sort((a, b) {
          var c = days[b].length.compareTo(days[a].length);
          if (c == 0) c = counts[b].compareTo(counts[a]);
          return c != 0 ? c : firstSeen[a].compareTo(firstSeen[b]);
        });
      final extras = byCount.sublist(2);
      if (extras.any((s) =>
          counts[s] >= minGroupMemberMessages &&
          days[s].length >= minGroupMemberDays)) {
        manySenders = true;
      } else {
        final drop = extras.toSet();
        for (var k = 0; k < n; k++) {
          if (accept[k] != 0 && snd[k] >= 0 && drop.contains(snd[k])) {
            accept[k] = 0;
            pasted++;
          }
        }
        kept = [
          for (final s in present)
            if (!drop.contains(s)) s,
        ];
      }
    }

    var demoted = 0;
    for (var k = 0; k < n; k++) {
      if (accept[k] == 0) demoted++;
    }

    final format = WaFormat(
      style: style,
      dateOrder: order,
      dateOrderAmbiguous: ambiguous,
      accept: accept,
      participants: [for (final s in kept) senderNames[s]],
      manySenders: manySenders,
      demotedHeaders: demoted,
      pastedLines: pasted,
      hasSeconds: seconds * 2 > inStyle,
      twelveHour: twelve * 2 > inStyle,
      arabicDigits: arabic * 2 > inStyle,
    );
    return WaDecision(format, t);
  }
}

/// Reads the whole chat text once and decides its format. The parser does
/// this as part of its own single pass; this function is for tools and tests.
///
/// Throws [FlashbackException] with `notWhatsApp` or `nonGregorianCalendar`.
Future<WaFormat> sniffWhatsApp(
  ByteSource source, {
  DateOrder? dateOrder,
  DateTime? now,
}) async {
  final h = WaHeader();
  final candidates = WaCandidates();
  await forEachLine(source, (line) {
    if (h.match(line)) candidates.add(h, line);
  });
  return candidates.decide(dateOrder: dateOrder, now: now).format;
}

const int _bitIphone = 1;
const int _bitC1Year = 2;
const int _bitC3Four = 4;
const int _shiftC1Digits = 8;
const int _shiftC3Digits = 12;
const int _bitArabic = 16;
const int _bitSeconds = 32;
const int _bitTwelve = 64;

class _Score {
  _Score(this.jumps, this.span);
  final int jumps;
  final double span;
}

/// Backwards jumps and total time span of the file under one date order.
/// Dates that are invalid in this order count as jumps.
_Score _score(
  DateOrder order,
  int n,
  List<int> bits,
  int styleBit,
  double Function(DateOrder, int) ts,
) {
  var jumps = 0;
  var min = double.infinity, max = double.negativeInfinity;
  var prev = double.negativeInfinity;
  for (var k = 0; k < n; k++) {
    if (bits[k] & _bitIphone != styleBit) continue;
    final v = ts(order, k);
    if (v.isNaN) {
      jumps++;
      continue;
    }
    if (v < prev) jumps++;
    prev = v;
    if (v < min) min = v;
    if (v > max) max = v;
  }
  return _Score(jumps, max >= min ? max - min : double.infinity);
}

/// Marks the members of one longest non-decreasing subsequence of
/// `t[idx[0]], t[idx[1]], …`. O(m log m); O(m) when already sorted.
Uint8List _longestNonDecreasing(Float64List t, List<int> idx) {
  final m = idx.length;
  final inChain = Uint8List(m);
  var sorted = true;
  for (var j = 1; j < m; j++) {
    if (t[idx[j]] < t[idx[j - 1]]) {
      sorted = false;
      break;
    }
  }
  if (sorted) {
    inChain.fillRange(0, m, 1);
    return inChain;
  }
  final tails = <int>[]; // positions j, by chain length
  final prev = Int32List(m);
  // The first header of a file is always real: pasted text needs a message
  // to sit in. Anything earlier than it cannot be on the chain, which also
  // breaks ties between a real prefix and a pasted block of the same length.
  final floor = t[idx[0]];
  for (var j = 0; j < m; j++) {
    final x = t[idx[j]];
    if (x < floor) {
      prev[j] = -1;
      continue;
    }
    var lo = 0, hi = tails.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (t[idx[tails[mid]]] <= x) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    prev[j] = lo > 0 ? tails[lo - 1] : -1;
    if (lo == tails.length) {
      tails.add(j);
    } else {
      tails[lo] = j;
    }
  }
  for (var j = tails.last; j >= 0; j = prev[j]) {
    inChain[j] = 1;
  }
  return inChain;
}
