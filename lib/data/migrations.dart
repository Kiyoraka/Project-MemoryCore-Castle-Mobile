/// The database's history, one entry per version. An entry that has shipped is never edited: a change is a new entry.
///
/// Every kept thing has a [uid] that is unique on every device, the moment it was last edited, and, once deleted, the
/// moment of that. A deleted row loses its words and keeps its name, so another device can one day learn it is gone.
/// Times are milliseconds since 1970, UTC. Days are `YYYY-MM-DD` as the member's own calendar shows them.
const migrations = <List<String>>[
  [
    '''
CREATE TABLE companion (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  uid TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  member_name TEXT NOT NULL,
  character TEXT NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL
)''',
    '''
CREATE TABLE chat_lines (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  speaker TEXT NOT NULL CHECK (speaker IN ('member', 'companion')),
  words TEXT NOT NULL,
  cut_short INTEGER NOT NULL DEFAULT 0,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX chat_lines_made ON chat_lines (made_at)',
    '''
CREATE TABLE diary_pages (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  day TEXT NOT NULL,
  title TEXT NOT NULL,
  words TEXT NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX diary_pages_day ON diary_pages (day)',
    '''
CREATE TABLE reminders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  words TEXT NOT NULL,
  due_day TEXT,
  due_minute INTEGER CHECK (due_minute IS NULL OR (due_day IS NOT NULL AND due_minute BETWEEN 0 AND 1439)),
  done_at INTEGER,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX reminders_due ON reminders (due_day)',
    '''
CREATE TABLE notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  words TEXT NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    '''
CREATE TABLE places (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  address TEXT NOT NULL,
  latitude REAL NOT NULL,
  longitude REAL NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    '''
CREATE TABLE preferences (
  name TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  edited_at INTEGER NOT NULL
)''',
  ],
  [
    // A key as Android's Keystore locked it, and its last four characters so the member can tell which one it is.
    '''
CREATE TABLE locked_keys (
  name TEXT PRIMARY KEY,
  locked TEXT NOT NULL,
  tail TEXT NOT NULL,
  edited_at INTEGER NOT NULL
)''',
    // Google lets an app keep a place's id, but not its name or address, and its position only for 30 days. So a
    // place is kept under the member's own name for it, and [located_at] says when its position was last asked.
    'DROP TABLE places',
    '''
CREATE TABLE places (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  google_id TEXT,
  latitude REAL,
  longitude REAL,
  located_at INTEGER,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER,
  CHECK (deleted_at IS NOT NULL OR google_id IS NOT NULL OR (latitude IS NOT NULL AND longitude IS NOT NULL))
)''',
  ],
  [
    // What the member chose to report, until it has gone. Then its words are wiped.
    '''
CREATE TABLE reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  kind TEXT NOT NULL CHECK (kind IN ('answer', 'problem')),
  reason TEXT NOT NULL,
  words TEXT NOT NULL,
  made_at INTEGER NOT NULL,
  gone_at INTEGER
)''',
  ],
  [
    // What the member counts. [target] is this one's own number; none means the number chosen for all.
    '''
CREATE TABLE zikir (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  meaning TEXT NOT NULL,
  arabic TEXT NOT NULL,
  target INTEGER CHECK (target IS NULL OR target > 0),
  position INTEGER NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    // The five everyone begins with. They carry the same names on every phone, and the oldest edit there is, so any
    // change a member made to one of them wins over this.
    """
INSERT INTO zikir (uid, name, meaning, arabic, position, made_at, edited_at) VALUES
  ('555bc3d0-522e-4a31-a2a6-76f71b03b700', 'Subhanallah', 'Glory be to Allah', 'سُبْحَانَ ٱللَّٰهِ', 1, 0, 0),
  ('c73309e1-8cee-4d6a-98f4-befbcde2e087', 'Alhamdulillah', 'All praise is for Allah', 'ٱلْحَمْدُ لِلَّٰهِ', 2, 0, 0),
  ('6cebd4d9-1bfb-46de-94d8-4d8b6c5c7d54', 'Allahu Akbar', 'Allah is the Greatest', 'ٱللَّٰهُ أَكْبَرُ', 3, 0, 0),
  ('b99c6fbf-04a9-4d5e-bf73-ecf9489cd46a', 'Istighfar', 'I ask Allah for forgiveness', 'أَسْتَغْفِرُ ٱللَّٰهَ', 4, 0, 0),
  ('7a76f92b-dc51-4c77-9f63-19eb654d4368', 'Selawat', 'O Allah, bless Muhammad', 'ٱللَّٰهُمَّ صَلِّ عَلَىٰ مُحَمَّدٍ', 5, 0, 0)""",
    // What was counted on a day. A day may have more than one row, and they are added up: a phone only counts on in a
    // row it made itself ([here]), so a day brought back from a backup is never counted over. [place] is how far the
    // round now open has come.
    '''
CREATE TABLE zikir_days (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  zikir TEXT NOT NULL,
  day TEXT NOT NULL,
  count INTEGER NOT NULL CHECK (count >= 0),
  rounds INTEGER NOT NULL CHECK (rounds >= 0),
  place INTEGER NOT NULL CHECK (place >= 0),
  here INTEGER NOT NULL DEFAULT 0,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX zikir_days_day ON zikir_days (day)',
  ],
  [
    // Obligatory prayers the member missed, from one day to another; both are the same for a single day. Only a
    // deleted row holds none.
    '''
CREATE TABLE prayers_missed (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  prayer TEXT NOT NULL CHECK (prayer IN ('subuh', 'zohor', 'asar', 'maghrib', 'isyak')),
  count INTEGER NOT NULL CHECK (count > 0 OR (count = 0 AND deleted_at IS NOT NULL)),
  from_day TEXT NOT NULL,
  to_day TEXT NOT NULL CHECK (to_day >= from_day),
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    // One row for each prayer that was replaced, and when.
    '''
CREATE TABLE prayers_replaced (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  prayer TEXT NOT NULL CHECK (prayer IN ('subuh', 'zohor', 'asar', 'maghrib', 'isyak')),
  day TEXT NOT NULL,
  minute INTEGER NOT NULL CHECK (minute BETWEEN 0 AND 1439),
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX prayers_replaced_day ON prayers_replaced (day)',
  ],
  [
    // The lataif. No [colour] is the neutral light, no [target] is no number: both are only ever the member's own.
    '''
CREATE TABLE lataif (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  colour INTEGER,
  target INTEGER CHECK (target IS NULL OR target > 0),
  position INTEGER NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    // The same names on every phone and the oldest edit there is, as for the five zikir.
    """
INSERT INTO lataif (uid, name, position, made_at, edited_at) VALUES
  ('7f7924ca-8144-46a5-afdc-103850c8486b', 'Qalbi', 1, 0, 0),
  ('b0708661-1fa1-4f4f-9f8b-565659ed0383', 'Ruh', 2, 0, 0),
  ('12e5d3db-ef23-4a4e-8486-d90da983e631', 'Sirr', 3, 0, 0),
  ('572586d9-400a-4f8d-8aff-34da042e69b0', 'Khafi', 4, 0, 0),
  ('5132f988-ae11-457d-961d-39eaee317737', 'Akhfa', 5, 0, 0),
  ('55068272-c69c-4fce-9fab-ec634064031f', 'Nafs', 6, 0, 0),
  ('3fe1e1a2-33ba-40ba-af0d-95f6c53009c5', 'Kulli', 7, 0, 0)""",
    // As zikir_days, for the lataif.
    '''
CREATE TABLE lataif_days (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  latifa TEXT NOT NULL,
  day TEXT NOT NULL,
  count INTEGER NOT NULL CHECK (count >= 0),
  rounds INTEGER NOT NULL CHECK (rounds >= 0),
  place INTEGER NOT NULL CHECK (place >= 0),
  here INTEGER NOT NULL DEFAULT 0,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX lataif_days_day ON lataif_days (day)',
  ],
  [
    // What came to the member's heart after the zikir of a latifa, in their own words.
    '''
CREATE TABLE warid (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uid TEXT NOT NULL UNIQUE,
  latifa TEXT NOT NULL,
  day TEXT NOT NULL,
  words TEXT NOT NULL,
  made_at INTEGER NOT NULL,
  edited_at INTEGER NOT NULL,
  deleted_at INTEGER
)''',
    'CREATE INDEX warid_day ON warid (day)',
  ],
];
