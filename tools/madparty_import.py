"""Imports the Mad Party Games list (used with permission) into the card files.
Usage: python -I tools/madparty_import.py [--no-explicit]
  - reads tools/madparty_{en,nl}_raw.json (500 truths + 500 dares, aligned by number)
  - removes duplicates, assigns a level, marks explicit cards with "e": 1
  - writes/merges into content_en.json and content_nl.json (ids mp-...)
  --no-explicit removes every card marked explicit (use if App Review objects)."""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "TruthOrDare", "Resources", "Content")
NO_EXPLICIT = "--no-explicit" in sys.argv

EXPLICIT = r"\b(sex|sexual|sexually|orgasm\w*|oral|porn\w*|masturbat\w*|69|toys?|naked|nude|nudes|genital\w*|foreplay|lick\w*|tongue|undress\w*|vibrator|handcuff\w*|threesome|virginity|bdsm|kinky|kink)\b"
SPICY = r"\b(kiss\w*|massage\w*|strip\w*|lingerie|fantas\w*|turn(s|ed)? (you )?on|seduc\w*|bed|naughty|intimate\w*|sensual\w*|sexy|blindfold\w*|tease|teasing|lap ?dance|underwear|shower|bath|moan\w*|bite|neck|whipped cream|ice cube|role[- ]?play\w*|dirty|erotic\w*|desire\w*|aroused|horny|spank\w*|tied|tie up)\b"

def level_for(text, kind):
    t = text.lower()
    if re.search(EXPLICIT, t):
        # Questions about experiences are less explicit than acts; flag only dares + hard topics.
        hard = re.search(r"\b(orgasm\w*|porn\w*|masturbat\w*|oral|69|vibrator|toys?)\b", t)
        return "extreme", (kind == "d" or bool(hard))
    if re.search(SPICY, t):
        return "spicy", False
    return "flirty", False

def partnerize_en(text):
    text = re.sub(r"\b[Yy]our partner(’|')s\b", "{partner}'s", text)
    return re.sub(r"\b[Yy]our partner\b", "{partner}", text)

def partnerize_nl(text):
    text = re.sub(r"\b(je|jouw|Je|Jouw) partner\b", "{partner}", text)
    return text

def main():
    en = json.load(open(os.path.join(ROOT, "tools", "madparty_en_raw.json"), encoding="utf-8"))
    nl = json.load(open(os.path.join(ROOT, "tools", "madparty_nl_raw.json"), encoding="utf-8"))
    new_en, new_nl, seen = [], [], set()
    counts = {}
    for kind, key in (("t", "truths"), ("d", "dares")):
        for i, (te, tn) in enumerate(zip(en[key], nl[key]), 1):
            norm = re.sub(r"\W+", " ", te.lower()).strip()
            if norm in seen:
                continue
            seen.add(norm)
            level, explicit = level_for(te, kind)
            if explicit and NO_EXPLICIT:
                continue
            if kind == "d":
                pe, pn = partnerize_en(te), partnerize_nl(tn)
                if ("{partner}" in pe) != ("{partner}" in pn):  # keep both in sync
                    pe, pn = te, tn
                te, tn = pe, pn
            cid = f"mp-{kind}-{i:03d}"
            base = {"id": cid, "l": level, "k": kind}
            if explicit:
                base["e"] = 1
            new_en.append({**base, "x": te})
            new_nl.append({**base, "x": tn})
            counts[(level, kind, explicit)] = counts.get((level, kind, explicit), 0) + 1
    for lang, new in (("en", new_en), ("nl", new_nl)):
        path = os.path.join(CONTENT, f"content_{lang}.json")
        data = json.load(open(path, encoding="utf-8"))
        data["cards"] = [c for c in data["cards"] if not c["id"].startswith("mp-")] + new
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)
    for k in sorted(counts):
        print(k, counts[k])
    print("imported", len(new_en), "cards (explicit removed)" if NO_EXPLICIT else "cards")

if __name__ == "__main__":
    main()
