"""Bir sayıyı baştan sona üretir: kaynaklar -> özetler -> public/issues/*.json

Çalıştırma:  python build_issue.py
Sabah sayısı 08:00, akşam sayısı 20:00 tarihlidir. Her sayı, bir önceki sayının
hazırlandığı andan bu yana çıkan bütün haberleri kapsar.
"""
from __future__ import annotations

import json
import logging
import sys
from datetime import datetime, timedelta

from fetch import HERE, TZ, Reddit, fetch_subsection, load_sections
from scores import matches_for, team_cards
from summarize import editor_note, has_provider, load_env, summarize

ISSUES = HERE.parent / "public" / "issues"
CACHE = HERE / "cache.json"
KEEP = 7
EDITION_HOURS = {"sabah": 8, "aksam": 20}
NOON = 14                           # bu saatten önce üretilen sayı sabah sayısıdır
OVERLAP = timedelta(hours=2)        # RSS'e geç düşen haberler kaçmasın; tekrarları cache eler
FIRST_WINDOW = timedelta(hours=24)
MAX_WINDOW = timedelta(hours=48)
log = logging.getLogger("build")


def read_json(path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return default


def write_json(path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")


def identify(now: datetime, index: list[dict]) -> dict:
    """Aynı sayı yeniden üretilirse kimliği ve numarası değişmez."""
    edition = "sabah" if now.hour < NOON else "aksam"
    issue_id = f"{now:%Y-%m-%d}-{edition}"
    same = next((e for e in index if e["id"] == issue_id), None)
    number = same["number"] if same else max((e["number"] for e in index), default=0) + 1
    published = now.replace(hour=EDITION_HOURS[edition], minute=0, second=0, microsecond=0)
    return {"id": issue_id, "edition": edition, "number": number, "publishedAt": published.isoformat(),
            "builtAt": now.isoformat(timespec="seconds")}


def window_start(now: datetime, previous: dict | None) -> datetime:
    if previous is None:
        return now - FIRST_WINDOW
    return max(datetime.fromisoformat(previous["builtAt"]) - OVERLAP, now - MAX_WINDOW)


def build() -> dict:
    now = datetime.now(TZ)
    index = read_json(ISSUES / "index.json", [])
    issue = identify(now, index)
    previous = next((e for e in index if e["id"] != issue["id"]), None)
    since = window_start(now, previous)
    log.info("%s (No. %d), %s sonrası haberler", issue["id"], issue["number"], since.strftime("%d.%m %H:%M"))
    used = {url: owner for url, owner in read_json(CACHE, {}).items() if owner != issue["id"]}
    reddit = Reddit()
    sections, count = [], 0
    for section in load_sections():
        subsections = []
        for sub in sorted(section["subsections"], key=lambda s: not s.get("early")):
            items = fetch_subsection(sub, since, set(used), reddit)
            articles = summarize(sub, items)
            used.update({item.url: issue["id"] for item in items})
            for article in articles:
                count += 1
                article["id"] = f"a{count:03d}"
            matches = matches_for(sub.get("scores", ""))
            if articles:
                subsections.append({"id": sub["id"], "title": sub["title"], "matches": matches, "articles": articles})
        order = [sub["id"] for sub in section["subsections"]]
        subsections.sort(key=lambda s: order.index(s["id"]))
        if subsections:
            sections.append({"id": section["id"], "title": section["title"], "summary": "", "subsections": subsections})
    if not sections:
        raise SystemExit("Hiçbir kaynaktan haber gelmedi, sayı yazılmadı.")
    note = editor_note(sections, issue["edition"])
    for section in sections:
        section["summary"] = note.sections.get(section["id"], "")
    issue.update(greeting=note.greeting, editorNote=note.editorNote, headlines=note.headlines,
                 teams=team_cards(), sections=sections)
    publish(issue, index, used)
    log.info("Sayı hazır: %d haber, %s", count, "yapay zeka özetli" if has_provider() else "yapay zeka anahtarı yok, alıntılı")
    return issue


def publish(issue: dict, index: list[dict], used: dict[str, str]) -> None:
    entry = {key: issue[key] for key in ("id", "edition", "number", "publishedAt", "builtAt")}
    index = sorted([entry] + [e for e in index if e["id"] != issue["id"]], key=lambda e: e["publishedAt"], reverse=True)
    for old in index[KEEP:]:
        (ISSUES / f"{old['id']}.json").unlink(missing_ok=True)
    index = index[:KEEP]
    write_json(ISSUES / f"{issue['id']}.json", issue)
    write_json(ISSUES / "latest.json", issue)
    write_json(ISSUES / "index.json", index)
    kept = {e["id"] for e in index}
    write_json(CACHE, {url: owner for url, owner in used.items() if owner in kept})


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    load_env()
    build()
