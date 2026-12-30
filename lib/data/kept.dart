import 'dart:math';

import 'package:flutter/foundation.dart';

import '../qadha/prayer.dart';

typedef Cells = Map<String, Object?>;

final _random = Random.secure();

/// A name no other device will give to anything (UUID, version 4).
String newUid() {
  final bytes = [for (var i = 0; i < 16; i++) _random.nextInt(256)];
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}

DateTime? _time(Object? ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms as int);

/// One thing the phone keeps. [toRow] is what the member wrote; the shelf adds the names and times.
abstract class Kept {
  Kept({String? uid, this.id}) : uid = uid ?? newUid();

  Kept.fromRow(Cells row) : uid = row['uid']! as String, id = row['id'] as int?;

  final String uid;

  /// This phone's own number for it, given when it is first kept. It means nothing on another device.
  final int? id;

  Cells toRow();
}

class ChatLine extends Kept {
  ChatLine({super.uid, super.id, required this.fromMember, required this.words, this.cutShort = false, this.madeAt});

  ChatLine.fromRow(super.row)
    : fromMember = row['speaker'] == 'member',
      words = row['words']! as String,
      cutShort = row['cut_short'] == 1,
      madeAt = _time(row['made_at']),
      super.fromRow();

  final bool fromMember;
  final String words;

  /// The answer was stopped, or the connection was lost, before its end.
  final bool cutShort;
  final DateTime? madeAt;

  @override
  Cells toRow() => {'speaker': fromMember ? 'member' : 'companion', 'words': words, 'cut_short': cutShort ? 1 : 0};
}

class DiaryPage extends Kept {
  DiaryPage({super.uid, super.id, required this.day, required this.title, required this.words});

  DiaryPage.fromRow(super.row)
    : day = row['day']! as String,
      title = row['title']! as String,
      words = row['words']! as String,
      super.fromRow();

  final String day;
  final String title;
  final String words;

  @override
  Cells toRow() => {'day': day, 'title': title, 'words': words};
}

class Reminder extends Kept {
  Reminder({super.uid, super.id, required this.words, this.dueDay, this.dueMinute, this.doneAt});

  Reminder.fromRow(super.row)
    : words = row['words']! as String,
      dueDay = row['due_day'] as String?,
      dueMinute = row['due_minute'] as int?,
      doneAt = _time(row['done_at']),
      super.fromRow();

  final String words;
  final String? dueDay;

  /// Minutes after midnight; none means some time that day.
  final int? dueMinute;
  final DateTime? doneAt;

  bool get done => doneAt != null;

  /// When it rings, by the clock on the wall wherever the phone is.
  DateTime? get ringsAt {
    if (dueDay == null || dueMinute == null) return null;
    final day = DateTime.parse(dueDay!);
    return DateTime(day.year, day.month, day.day, dueMinute! ~/ 60, dueMinute! % 60);
  }

  Reminder ticked(DateTime? at) =>
      Reminder(uid: uid, id: id, words: words, dueDay: dueDay, dueMinute: dueMinute, doneAt: at);

  @override
  Cells toRow() => {
    'words': words,
    'due_day': dueDay,
    'due_minute': dueMinute,
    'done_at': doneAt?.millisecondsSinceEpoch,
  };
}

class Note extends Kept {
  Note({super.uid, super.id, required this.words});

  Note.fromRow(super.row) : words = row['words']! as String, super.fromRow();

  final String words;

  @override
  Cells toRow() => {'words': words};
}

/// A place under the member's own name for it. One found through Google keeps Google's id, and its position only for
/// a while ([locatedAt]); one pinned by hand is the member's own.
class Place extends Kept {
  Place({super.uid, super.id, required this.name, this.googleId, this.latitude, this.longitude, this.locatedAt})
    : assert(googleId != null || (latitude != null && longitude != null));

  Place.fromRow(super.row)
    : name = row['name']! as String,
      googleId = row['google_id'] as String?,
      latitude = (row['latitude'] as num?)?.toDouble(),
      longitude = (row['longitude'] as num?)?.toDouble(),
      locatedAt = _time(row['located_at']),
      super.fromRow();

  final String name;
  final String? googleId;
  final double? latitude;
  final double? longitude;
  final DateTime? locatedAt;

  @override
  Cells toRow() => {
    'name': name,
    'google_id': googleId,
    'latitude': latitude,
    'longitude': longitude,
    'located_at': googleId == null ? null : locatedAt?.millisecondsSinceEpoch,
  };
}

/// Something the member counts, by its name, its meaning and its Arabic.
class Zikir extends Kept {
  Zikir({
    super.uid,
    super.id,
    required this.name,
    this.meaning = '',
    this.arabic = '',
    this.target,
    required this.position,
  });

  Zikir.fromRow(super.row)
    : name = row['name']! as String,
      meaning = row['meaning']! as String,
      arabic = row['arabic']! as String,
      target = row['target'] as int?,
      position = row['position']! as int,
      super.fromRow();

  final String name;
  final String meaning;
  final String arabic;

  /// Its own number; none means the number chosen for all.
  final int? target;
  final int position;

  @override
  Cells toRow() => {'name': name, 'meaning': meaning, 'arabic': arabic, 'target': target, 'position': position};
}

/// What was counted of one zikir on one day, on one phone.
class ZikirDay extends Kept {
  ZikirDay({
    super.uid,
    super.id,
    required this.zikir,
    required this.day,
    this.count = 0,
    this.rounds = 0,
    this.place = 0,
    this.here = true,
  });

  ZikirDay.fromRow(super.row)
    : zikir = row['zikir']! as String,
      day = row['day']! as String,
      count = row['count']! as int,
      rounds = row['rounds']! as int,
      place = row['place']! as int,
      here = row['here'] == 1,
      super.fromRow();

  final String zikir;
  final String day;
  final int count;
  final int rounds;

  /// How far the round now open has come.
  final int place;

  /// This phone made the row, so it may count on in it.
  final bool here;

  ZikirDay at({int? count, int? rounds, required int place}) => ZikirDay(
    uid: uid,
    zikir: zikir,
    day: day,
    count: count ?? this.count,
    rounds: rounds ?? this.rounds,
    place: place,
    here: here,
  );

  @override
  Cells toRow() => {'zikir': zikir, 'day': day, 'count': count, 'rounds': rounds, 'place': place, 'here': here ? 1 : 0};
}

/// How many of one prayer were missed from one day to another. Both days are the same for a single day.
class MissedPrayers extends Kept {
  MissedPrayers({
    super.uid,
    super.id,
    required this.prayer,
    required this.count,
    required this.fromDay,
    required this.toDay,
  });

  MissedPrayers.fromRow(super.row)
    : prayer = Prayer.values.byName(row['prayer']! as String),
      count = row['count']! as int,
      fromDay = row['from_day']! as String,
      toDay = row['to_day']! as String,
      super.fromRow();

  final Prayer prayer;
  final int count;
  final String fromDay;
  final String toDay;

  @override
  Cells toRow() => {'prayer': prayer.name, 'count': count, 'from_day': fromDay, 'to_day': toDay};
}

/// One prayer that was replaced, and when.
class ReplacedPrayer extends Kept {
  ReplacedPrayer({super.uid, super.id, required this.prayer, required this.day, required this.minute});

  ReplacedPrayer.fromRow(super.row)
    : prayer = Prayer.values.byName(row['prayer']! as String),
      day = row['day']! as String,
      minute = row['minute']! as int,
      super.fromRow();

  final Prayer prayer;
  final String day;

  /// Minutes after midnight.
  final int minute;

  @override
  Cells toRow() => {'prayer': prayer.name, 'day': day, 'minute': minute};
}

/// One of the lataif, in the colour and with the number the member gave it.
class Latifa extends Kept {
  Latifa({super.uid, super.id, required this.name, this.colour, this.target, required this.position});

  Latifa.fromRow(super.row)
    : name = row['name']! as String,
      colour = row['colour'] as int?,
      target = row['target'] as int?,
      position = row['position']! as int,
      super.fromRow();

  final String name;

  /// As alpha, red, green and blue in one number; none is the neutral light.
  final int? colour;

  /// None means it is counted on without an end.
  final int? target;
  final int position;

  @override
  Cells toRow() => {'name': name, 'colour': colour, 'target': target, 'position': position};
}

/// What was counted of one latifa on one day, on one phone: a [ZikirDay] on a shelf of its own.
class LatifaDay extends ZikirDay {
  LatifaDay({
    super.uid,
    super.id,
    required String latifa,
    required super.day,
    super.count,
    super.rounds,
    super.place,
    super.here,
  }) : super(zikir: latifa);

  LatifaDay.fromRow(Cells row) : super.fromRow({...row, 'zikir': row['latifa']});

  String get latifa => zikir;

  @override
  LatifaDay at({int? count, int? rounds, required int place}) => LatifaDay(
    uid: uid,
    latifa: latifa,
    day: day,
    count: count ?? this.count,
    rounds: rounds ?? this.rounds,
    place: place,
    here: here,
  );

  @override
  Cells toRow() => {...super.toRow()..remove('zikir'), 'latifa': latifa};
}

/// What came to the member's heart after the zikir of a latifa, in their own words.
class Warid extends Kept {
  Warid({super.uid, super.id, required this.latifa, required this.day, required this.words});

  Warid.fromRow(super.row)
    : latifa = row['latifa']! as String,
      day = row['day']! as String,
      words = row['words']! as String,
      super.fromRow();

  final String latifa;
  final String day;
  final String words;

  @override
  Cells toRow() => {'latifa': latifa, 'day': day, 'words': words};
}

/// Who the companion is, and whom it speaks with. There is one.
@immutable
class Companion {
  const Companion({required this.name, required this.memberName, required this.character});

  Companion.fromRow(Cells row)
    : name = row['name']! as String,
      memberName = row['member_name']! as String,
      character = row['character']! as String;

  final String name;
  final String memberName;
  final String character;
}
