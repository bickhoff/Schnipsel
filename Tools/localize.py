#!/usr/bin/env python3
"""Hält die Übersetzungen mit dem Code in Einklang.

Liest die Schlüssel, die der Swift-Compiler beim Bauen meldet (-emit-localized-strings),
und prüft, ob Resources/en.lproj/Localizable.strings jeden davon übersetzt.
Ohne Xcode gibt es kein String Catalog-Werkzeug, daher dieser kleine Ersatz.

    python3 Tools/localize.py           # nur prüfen
"""
import glob, json, os, re, subprocess, sys, tempfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = tempfile.mkdtemp()
subprocess.run(["swift", "build", "-Xswiftc", "-emit-localized-strings",
                "-Xswiftc", "-emit-localized-strings-path", "-Xswiftc", out],
               cwd=root, check=True, stdout=subprocess.DEVNULL)
keys = set()
for path in glob.glob(os.path.join(out, "*.stringsdata")):
    for entries in json.load(open(path))["tables"].values():
        keys.update(e["key"] for e in entries)
all_keys = set(keys)
# Reine Zahlen oder Platzhalter brauchen keine Übersetzung.
keys = {k for k in keys if re.search(r"[A-Za-zÄÖÜäöüß]", re.sub(r"%(lld|@|%)", "", k))}

pattern = re.compile(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', re.M)
english = {m.group(1).encode().decode("unicode_escape").encode("latin-1").decode("utf-8"): m.group(2)
           for m in pattern.finditer(open(os.path.join(root, "Resources/en.lproj/Localizable.strings")).read())}
missing = sorted(keys - english.keys())
unused = sorted(english.keys() - all_keys)
for key in missing: print("fehlt:   ", key)
for key in unused: print("unbenutzt:", key)
print(f"{len(keys)} Schlüssel, {len(missing)} fehlen, {len(unused)} unbenutzt")
sys.exit(1 if missing else 0)
