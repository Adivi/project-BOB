#!/usr/bin/env python3
"""Esporta src/shared/Strings.lua in localization/strings.csv.

Il CSV serve a traduttori e revisori (e come base per la
LocalizationTable di Roblox). La fonte di verita resta Strings.lua:
dopo averlo modificato, riesegui questo script.

Uso: python3 tools/export_localization_csv.py
"""

import csv
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "src" / "shared" / "Strings.lua"
OUTPUT = ROOT / "localization" / "strings.csv"

text = SOURCE.read_text(encoding="utf-8")

# Trova le tabelle lingua:  en = { ... },  it = { ... },
languages = {}
for match in re.finditer(r"\n\t(\w+) = \{\n(.*?)\n\t\},", text, re.DOTALL):
    code, body = match.groups()
    entries = dict(re.findall(r'\["([^"]+)"\] = "([^"]*)"', body))
    if entries:
        languages[code] = entries

if "en" not in languages:
    sys.exit("Tabella 'en' non trovata in Strings.lua")

codes = ["en"] + sorted(c for c in languages if c != "en")
keys = list(languages["en"].keys())

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
with OUTPUT.open("w", newline="", encoding="utf-8") as handle:
    writer = csv.writer(handle)
    writer.writerow(["Key", "Source"] + codes)
    for key in keys:
        writer.writerow([key, languages["en"][key]] +
                        [languages[code].get(key, "") for code in codes])

missing = {code: [k for k in keys if k not in languages[code]]
           for code in codes if code != "en"}
for code, absent in missing.items():
    if absent:
        print(f"ATTENZIONE: {code} manca di {len(absent)} chiavi: {absent}")
print(f"Scritte {len(keys)} chiavi x {len(codes)} lingue in {OUTPUT}")
