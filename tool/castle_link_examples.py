"""Makes docs/castle-link-examples.json: what both sides of Castle Link must agree on, letter for letter.

Run from the repo: python tool/castle_link_examples.py   (needs the `cryptography` package)
Everything in it is made up, and fixed, so the file is the same each time.
"""
import base64
import hashlib
import hmac
import json
import pathlib
import uuid

from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.hkdf import HKDF


def b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def tight(value) -> str:
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


SECRET = bytes(range(32))
PHONE = "6f1d2c3b-4a59-4e68-8f70-112233445566"
CASTLE = "0a1b2c3d-4e5f-4a6b-8c7d-8899aabbccdd"
KEYS = {
    name: HKDF(algorithm=hashes.SHA256(), length=32, salt=b"castle-link/1", info=name.encode()).derive(SECRET)
    for name in ("phone>castle", "castle>phone", "find")
}


def seal(way: str, n: int, iv: bytes, message: dict, question: int | None = None) -> dict:
    data = f"castle-link/1|{way}|{PHONE}|{n}" + ("" if question is None else f"|{question}")
    plain = tight(message)
    box = AESGCM(KEYS[way]).encrypt(iv, plain.encode(), data.encode())
    return {
        "way": way,
        "question": question,
        "additionalData": data,
        "plain": plain,
        "sealed": {"v": 1, "phone": PHONE, "n": n, "iv": b64(iv), "box": b64(box)},
    }


def mac(words: str) -> str:
    return b64(hmac.new(KEYS["find"], words.encode(), hashlib.sha256).digest())


def note(uid, words, at, base=None):
    return {"uid": uid, "type": "note", "editedAt": at, **({} if base is None else {"base": base}), "words": words}


def page(uid, title, words, at, base=None):
    return {**note(uid, words, at, base), "type": "diary", "day": "2026-12-30", "title": title}


def gone(uid, kind, at, base):
    return {"uid": uid, "type": kind, "editedAt": at, "base": base, "deleted": True}


A, B = "11111111-1111-4111-8111-111111111111", "22222222-2222-4222-8222-222222222222"
beside = str(uuid.uuid5(uuid.UUID(A), "phone|300"))
R = "a" * 21 + "A"

code = {
    "v": 1, "castle": CASTLE, "name": "Study PC", "phone": PHONE, "secret": b64(SECRET),
    "hosts": ["192.168.1.20"], "port": 47117,
}

examples = {
    "about": "Made by tool/castle_link_examples.py. Rules: docs/castle-link.md. Nothing here is real.",
    "code": {"text": "castle-link:" + b64(tight(code).encode()), "means": code},
    "keys": {name: b64(key) for name, key in KEYS.items()},
    "sealed": [
        seal("phone>castle", 1, bytes(12), {"kind": "hello", "name": "My phone", "now": 1798620000000}),
        seal("castle>phone", 1, bytes([1] * 12),
             {"kind": "hello", "name": "Study PC", "now": 1798620000500, "companion": "Nova", "member": "Sam"}, 1),
        seal("phone>castle", 2, bytes([2] * 12), {"kind": "say", "id": A, "words": "Selamat malam, 世界 🌙"}),
    ],
    "find": {
        "r": R, "port": 47117,
        "ask": mac(f"ask|{PHONE}|{R}"), "here": mac(f"here|{PHONE}|{R}|47117"),
    },
    "merge": [
        {"why": "only the phone changed", "phone": note(A, "new", 200, 100), "castle": note(A, "old", 100, 100),
         "ends": [note(A, "new", 200)], "kept": []},
        {"why": "the same words on both", "phone": note(A, "same", 200, 100), "castle": note(A, "same", 300, 100),
         "ends": [note(A, "same", 300)], "kept": []},
        {"why": "a change is stronger than a delete", "phone": gone(A, "note", 400, 100),
         "castle": note(A, "changed", 200, 100), "ends": [note(A, "changed", 200)], "kept": []},
        {"why": "deleted here, untouched there", "phone": gone(A, "note", 400, 100), "castle": note(A, "old", 100, 100),
         "ends": [{"uid": A, "type": "note", "editedAt": 400, "deleted": True}], "kept": []},
        {"why": "both changed a note: the newer stands", "phone": note(A, "phone", 300, 100),
         "castle": note(A, "castle", 200, 100), "ends": [note(A, "phone", 300)], "kept": [note(A, "castle", 200)]},
        {"why": "both changed a note in the same moment: the Castle's stands", "phone": note(A, "phone", 300, 100),
         "castle": note(A, "castle", 300, 100), "ends": [note(A, "castle", 300)], "kept": [note(A, "phone", 300)]},
        {"why": "both changed a page: both are kept", "phone": page(A, "Mine", "from the phone", 300, 100),
         "castle": page(A, "Hers", "from the Castle", 400, 100),
         "ends": [page(A, "Hers", "from the Castle", 400), page(beside, "Mine", "from the phone", 300)], "kept": []},
        {"why": "the first time, the same words are one", "phone": note(B, "Milk, eggs ", 300),
         "castle": note(A, "Milk, eggs", 200),
         "ends": [note(A, "Milk, eggs", 200), {"uid": B, "type": "note", "editedAt": 300, "deleted": True}], "kept": []},
    ],
}

out = pathlib.Path(__file__).parent.parent / "docs" / "castle-link-examples.json"
out.write_text(json.dumps(examples, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
print(f"{out.name}: {len(examples['sealed'])} sealed, {len(examples['merge'])} merges")
