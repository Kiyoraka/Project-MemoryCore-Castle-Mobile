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
];
