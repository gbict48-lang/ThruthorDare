"""Validates all translations against English.
Usage: python -I tools/validate_l10n.py [repo_root]
Checks: content ids complete, {partner} preserved, JSON valid, .strings syntax,
all keys present, printf placeholders identical."""
import json, os, re, sys

root = sys.argv[1] if len(sys.argv) > 1 else "."
res = os.path.join(root, "TruthOrDare", "Resources")
LINE = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;\s*$')
PH = re.compile(r'%(?:\d+\$)?(?:l?[d@]|%)')

def parse_strings(path):
    out, errors = {}, []
    in_comment = False
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            s = line.strip()
            if in_comment:
                if "*/" in s: in_comment = False
                continue
            if not s or s.startswith("//"): continue
            if s.startswith("/*"):
                if "*/" not in s: in_comment = True
                continue
            m = LINE.match(line.rstrip("\n"))
            if not m:
                errors.append(f"{path}:{n}: bad line: {s[:80]}")
                continue
            out[m.group(1)] = m.group(2)
    return out, errors

def norm_ph(s):
    # %1$ld and %ld are equivalent for comparing; keep order-insensitive multiset
    return sorted(re.sub(r'\d+\$', '', p) for p in PH.findall(s))

en_strings, errs = parse_strings(os.path.join(res, "en.lproj", "Localizable.strings"))
assert not errs, errs
en = json.load(open(os.path.join(res, "Content", "content_en.json"), encoding="utf-8"))
en_cards = {c["id"]: c for c in en["cards"]}
en_pens = {p["id"] for p in en["penalties"]}

problems = 0
langs = sorted(d[:-6] for d in os.listdir(res) if d.endswith(".lproj") and d != "en.lproj" and d != "Base.lproj")
for lang in langs:
    p = []
    sp = os.path.join(res, f"{lang}.lproj", "Localizable.strings")
    if os.path.exists(sp):
        s, e = parse_strings(sp)
        p += e
        for k, v in en_strings.items():
            if k not in s: p.append(f"missing key {k}")
            elif norm_ph(v) != norm_ph(s[k]): p.append(f"placeholder mismatch {k}: {s[k]!r}")
        for k in s:
            if k not in en_strings: p.append(f"unknown key {k}")
    else:
        p.append("no Localizable.strings")
    cp = os.path.join(res, "Content", f"content_{lang}.json")
    if os.path.exists(cp):
        try:
            c = json.load(open(cp, encoding="utf-8"))
            ids = {x["id"]: x for x in c["cards"]}
            untranslated = [i for i in en_cards if i not in ids]
            if untranslated:
                print(f"[{lang}] note: {len(untranslated)} card(s) not translated yet (hidden in that language)")
            for i, ec in en_cards.items():
                if i not in ids: continue
                tc = ids[i]
                if tc.get("l") != ec["l"] or tc.get("k") != ec["k"]: p.append(f"level/kind changed {i}")
                if ("{partner}" in ec["x"]) != ("{partner}" in tc.get("x", "")): p.append(f"{{partner}} mismatch {i}")
                if not tc.get("x", "").strip(): p.append(f"empty {i}")
            missing_p = en_pens - {x["id"] for x in c["penalties"]}
            if missing_p: p.append(f"missing penalties {sorted(missing_p)}")
        except Exception as ex:
            p.append(f"content json error: {ex}")
    else:
        p.append("no content file")
    status = "OK" if not p else f"{len(p)} problem(s)"
    print(f"[{lang}] {status}")
    for x in p[:25]: print("   ", x)
    problems += len(p)
print("languages:", ["en"] + langs)
sys.exit(1 if problems else 0)
