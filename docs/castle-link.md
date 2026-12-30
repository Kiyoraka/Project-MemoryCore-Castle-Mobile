# Castle Link, version 1

How a phone (MemoryCore Castle Mobile) and a Castle on a computer know each other, sync, and talk. Both sides follow this page and pass the same examples, [`castle-link-examples.json`](castle-link-examples.json), made by [`tool/castle_link_examples.py`](../tool/castle_link_examples.py). A change to a rule is a change here first, with a new version when an older side could not follow it.

Two roads carry the same sealed messages: the home Wi-Fi, and the member's own MySQL database outside the house.

## 1. Knowing each other

The Castle shows a QR code for two minutes. Its text is `castle-link:` and then this JSON in base64url without padding:

| Field | What |
|---|---|
| `v` | `1` |
| `castle` | the Castle's own UUID |
| `name` | what the computer is called, for the phone to show |
| `phone` | the UUID this phone will have |
| `secret` | 32 random bytes, base64url: new for every code |
| `hosts` | the computer's private addresses, such as `["192.168.1.20"]` |
| `port` | the port the Castle listens on |

The code belongs to the first phone that answers it with a correct `hello`; after that, or after two minutes, it opens nothing. A Castle knows at most five phones. Removing a phone deletes its secret at once. The secret is kept only in each side's own locked store, never in a database, a log or a backup.

## 2. The lock

From the secret, by HKDF-SHA256 with the salt `castle-link/1`, each side makes three keys of 32 bytes. The info is the name of the key: `phone>castle`, `castle>phone`, `find`.

A sealed message is this JSON:

| Field | What |
|---|---|
| `v` | `1` |
| `phone` | the phone's UUID |
| `n` | a whole number, larger than any this sender has used before, on either road |
| `iv` | 12 random bytes, base64url, new for every message |
| `box` | AES-256-GCM of the message's UTF-8 JSON with the 16-byte tag at its end, base64url |

The additional data of the seal is the text `castle-link/1|<way>|<phone>|<n>`, where `<way>` is `phone>castle` or `castle>phone`. An answer on the Wi-Fi adds `|<n of the question>`, so an answer can never be passed off as the answer to something else.

A receiver refuses, without saying why, a message whose seal does not open, whose `phone` it does not know, or whose `n` is not larger than the last one it took from that sender. Boxes from the database may arrive out of order, so there the last 1,000 numbers are remembered instead, and one that was seen is refused.

## 3. The home Wi-Fi

- The Castle listens only while the member has switched it on, and only on private networks.
- The phone sends `POST /castle-link` with a sealed message; the answer is `200` with a sealed message. Anything wrong is `404` with an empty body, the same for every reason.
- A body is at most 2 MB. More than 60 refused messages a minute from one address are not read.
- **Finding home again**: when no known address answers, the phone sends a UDP broadcast to the same port: `{"castleLink":1,"phone":<uuid>,"r":<16 random bytes>,"mac":<HMAC-SHA256 with the find key over "ask|<phone>|<r>">}`. A Castle that knows the phone answers the sender with `{"castleLink":1,"r":<the same>,"port":<port>,"mac":<over "here|<phone>|<r>|<port>">}`. Any other Castle stays silent.

## 4. The member's own database

- Both sides connect with TLS and check the server's certificate and name. Without that they do not connect.
- The Castle makes a database user for each phone, with rights on `phone_boxes` alone: `SELECT`, `INSERT` and `DELETE`.

```sql
CREATE TABLE phone_boxes (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  phone CHAR(36) NOT NULL,
  way CHAR(12) NOT NULL,          -- 'phone>castle' or 'castle>phone'
  n BIGINT UNSIGNED NOT NULL,
  sealed MEDIUMTEXT NOT NULL,     -- the sealed message, section 2
  made_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY one_of_each (phone, way, n),
  KEY by_age (made_at)
);
```

- A receiver deletes a box after it has kept what was in it. The Castle clears boxes older than 30 days. A box that was lost costs nothing: the next `sync` compares everything that has changed since both sides last agreed.

## 5. The messages

Every message has a `kind`. Unknown fields are ignored; an unknown `kind` is answered with `{"kind":"unknown"}`.

| Kind | From the phone | From the Castle |
|---|---|---|
| `hello` | `name` of the phone, `now` | `name`, `now`, `companion`, `member` |
| `sync` | `agreed`, `items`, `more`, `now` | `agreed`, `items`, `kept`, `more`, `now` |
| `say` | `id` (UUID), `words` (at most 8,000 letters) | `{"kind":"heard","id"}` at once |
| `answers` | `after` (the last answer the phone has) | `items`: `id`, `to` (the `id` it answers), `words`, `whole`, or `problem` in plain words |
| `bye` | the phone forgets the Castle | `{"kind":"bye"}`, and the Castle forgets the phone |

`now` is each side's clock in milliseconds since 1970, UTC. The phone adds the difference to its times before it sends them, so the Castle's clock counts for both.

A `say` with an `id` that was already heard is not said to the companion again. It reaches the companion by the same road, and under the same rules, as a message from Telegram.

## 6. An item

| Field | What |
|---|---|
| `uid` | its unique name on every device |
| `type` | `diary`, `reminder` or `note` |
| `editedAt` | when its words last changed, by the Castle's clock |
| `deleted` | `true` when it is gone; then nothing else but `uid`, `type`, `editedAt` and `base` |
| `base` | the `editedAt` both sides last agreed on; absent when the other side has never had it |
| `diary` | `day` (`YYYY-MM-DD`), `title` (255), `words` |
| `reminder` | `words` (255), `detail`, `day` or `null`, `minute` or `null`, `doneAt` or `null` |
| `note` | `words` |

`minute` (after midnight) exists only on the phone. The Castle keeps it beside the row and gives it back untouched, also when it changed the words; when it changed or cleared the day, `minute` is cleared too.

At most 200 items go in one message; `more` says that others follow. `agreed` names the last sync both sides finished; when they differ, the sender starts from the older one.

## 7. When both sides have an item

`changed` means: `editedAt` is not the `base`. The same rules run on both sides, and end the same.

1. Only one side changed: that one stands.
2. The words and fields are the same on both: they agree, with the larger `editedAt`.
3. One side deleted it and the other changed it: the change stands, and the item is back on both.
4. Both changed a **reminder** or a **note**: the larger `editedAt` stands; when equal, the Castle's. The other is kept for 30 days and can be brought back.
5. Both changed a **diary page**: the Castle's stays under its `uid`; the phone's becomes a new page of the same day, with a new `uid` made from both, so that both sides make the same one: UUID version 5 in the namespace of the item's `uid`, over the text `phone|<editedAt of the phone's>`.
6. The first time, items have no `base`. Two diary pages of the same day, or two reminders or notes, whose words are the same after spaces at both ends are cut, are one item: the smaller `uid` stands, and the other is taken as deleted.
