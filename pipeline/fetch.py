"""Kaynakları çeker: RSS/Atom, Google News araması, Reddit .rss.

Tek başına deneme:  python fetch.py nba
"""
from __future__ import annotations

import html
import json
import logging
import re
import sys
import time
from calendar import timegm
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote_plus, urlsplit

import feedparser
import requests
import trafilatura

HERE = Path(__file__).parent
TZ = timezone(timedelta(hours=3))  # Türkiye saati, yaz saati yok
USER_AGENT = "mcank-news/1.0 (personal RSS reader)"
TIMEOUT = 20
MAX_PER_FEED = 40       # 12 saatlik aralıkta hiçbir kaynağın haberi kesilmesin
MAX_FULL_TEXT = 16      # alt bölüm başına sayfası açılıp tam metni okunan haber
log = logging.getLogger("fetch")


@dataclass
class Item:
    title: str
    url: str
    source: str
    published: datetime
    text: str = ""
    image: str = ""
    lang: str = "tr"
    focus: str = ""
    is_search: bool = False     # Google News: bağlantı yönlendirme, metin yok
    comments: list[str] = field(default_factory=list)


def load_sections() -> list[dict]:
    return json.loads((HERE / "sources.json").read_text(encoding="utf-8"))["sections"]


def lower_tr(text: str) -> str:
    return text.replace("İ", "i").replace("I", "ı").lower()


def has_any(text: str, words: list[str]) -> bool:
    """Türkçe ve İngilizce küçük harf kurallarının ikisini de dener ("IGN", "Işık")."""
    return any(w in lower_tr(text) or w in text.lower() for w in words)


def strip_html(raw: str) -> str:
    raw = re.sub(r"(?is)<(script|style|figure|table).*?</\1>", " ", raw or "")
    raw = re.sub(r"(?i)<br\s*/?>|</p>|</li>|</h\d>", "\n", raw)
    text = html.unescape(re.sub(r"<[^>]+>", " ", raw))
    text = re.sub(r"[ \t\xa0]+", " ", text)
    return re.sub(r"\s*\n\s*", "\n", text).strip()


def get(url: str) -> requests.Response:
    response = requests.get(url, timeout=TIMEOUT, headers={"User-Agent": USER_AGENT})
    response.raise_for_status()
    return response


def is_web_url(url: str) -> bool:
    return urlsplit(url).scheme in ("http", "https")


def _width(media: dict) -> int:
    digits = re.match(r"\d+", str(media.get("width", "")))
    return int(digits.group()) if digits else 0


def _image_of(entry) -> str:
    best, best_width = "", -1
    for media in list(entry.get("media_content", [])) + list(entry.get("media_thumbnail", [])):
        url, width = media.get("url", ""), _width(media)
        if is_web_url(url) and "video" not in media.get("type", "") and width > best_width:
            best, best_width = url, width
    if best:
        return best
    for link in entry.get("links", []):
        if link.get("rel") == "enclosure" and "image" in link.get("type", "image"):
            return link.get("href", "")
    body = entry.get("summary", "") + "".join(c.get("value", "") for c in entry.get("content", []))
    found = re.search(r"""<img[^>]+src=["'](https?://[^"']+)""", body)
    return html.unescape(found.group(1)) if found else ""


def _published(entry) -> datetime | None:
    parsed = entry.get("published_parsed") or entry.get("updated_parsed")
    return datetime.fromtimestamp(timegm(parsed), TZ) if parsed else None


def fetch_feed(feed: dict, since: datetime) -> list[Item]:
    """Tek RSS/Atom kaynağı. Bozuk kaynak loglanır ve boş döner; sayı durmaz."""
    try:
        parsed = feedparser.parse(get(feed["url"]).content)
    except requests.RequestException as error:
        log.warning("KAYNAK HATASI %s (%s): %s", feed["name"], feed["url"], error)
        return []
    if not parsed.entries:
        log.warning("KAYNAK BOŞ %s (%s)", feed["name"], feed["url"])
    now = datetime.now(TZ)
    items = []
    for entry in parsed.entries:
        title, url, when = strip_html(entry.get("title", "")), entry.get("link", ""), _published(entry)
        if not title or not is_web_url(url) or when is None or when < since or when > now + timedelta(hours=1):
            continue
        bodies = [c.get("value", "") for c in entry.get("content", [])] + [entry.get("summary", "")]
        text = max((strip_html(b) for b in bodies), key=len)
        if feed.get("include") and not has_any(f"{title} {text[:400]}", feed["include"]):
            continue
        if feed.get("exclude") and has_any(title, feed["exclude"]):
            continue
        items.append(Item(title, url, feed["name"], min(when, now), text, _image_of(entry), feed.get("lang", "tr")))
    return sorted(items, key=lambda i: i.published, reverse=True)[:MAX_PER_FEED]


def fetch_search(query: str, since: datetime) -> list[Item]:
    """Google News araması. Başlıklar "Haber - Kaynak" biçimindedir."""
    url = f"https://news.google.com/rss/search?q={quote_plus(query + ' when:1d')}&hl=tr&gl=TR&ceid=TR:tr"
    items = fetch_feed({"name": "Google News", "url": url}, since)[:20]
    for item in items:
        item.is_search, item.text, item.image = True, "", ""
        title, _, source = item.title.rpartition(" - ")
        if title:
            item.title, item.source = title, source
    return items


class Reddit:
    """Herkese açık .rss adresleri. Reddit isteği reddederse o çalıştırmada bir daha denenmez."""

    def __init__(self) -> None:
        self.blocked = False

    def _feed(self, url: str) -> list:
        if self.blocked:
            return []
        time.sleep(2)
        try:
            return feedparser.parse(get(url).content).entries
        except requests.RequestException as error:
            status = getattr(error.response, "status_code", None)
            if status in (403, 429):
                self.blocked = True
                log.warning("Reddit isteği reddetti (%s); bu sayıda topluluk tepkisi yok.", status)
            else:
                log.warning("Reddit hatası %s: %s", url, error)
            return []

    def fetch(self, subreddits: list[str], since: datetime) -> list[Item]:
        items = []
        for name in subreddits:
            for rank, entry in enumerate(self._feed(f"https://www.reddit.com/r/{name}/top/.rss?t=day")[:15]):
                when = _published(entry)
                if when is None or when < since:
                    continue
                item = Item(strip_html(entry.title), entry.link, f"r/{name}", when,
                            strip_html(entry.get("summary", "")), lang="en")
                if rank < 3:
                    replies = self._feed(entry.link.rstrip("/") + "/.rss?sort=top&limit=11")[1:11]
                    item.comments = [strip_html(r.get("summary", ""))[:300] for r in replies]
                items.append(item)
        return items


def read_page(item: Item) -> None:
    """Haber sayfasından metni ve kapak görselini tamamlar; olmazsa RSS özeti kalır."""
    try:
        page = get(item.url).text
        data = trafilatura.bare_extraction(page, url=item.url, with_metadata=True, include_comments=False)
    except Exception as error:  # sayfa başına hata sayıyı durdurmasın
        log.info("Sayfa okunamadı %s: %s", item.url, error)
        return
    if data is None:
        return
    if data.text and len(data.text) > len(item.text):
        item.text = data.text
    if not item.image and is_web_url(data.image or ""):
        item.image = data.image


def _spread(items: list[Item]) -> list[Item]:
    """Önce öncelikli haberler, sonra kaynaklar sırayla; tek kaynak bütün hakkı yemesin."""
    turn: dict[str, int] = {}
    ranked = []
    for item in items:
        turn[item.source] = turn.get(item.source, 0) + 1
        ranked.append((0 if item.focus and turn[item.source] <= 4 else turn[item.source], item))
    return [item for _, item in sorted(ranked, key=lambda pair: pair[0])]


def _title_fits(title: str, sub: dict) -> bool:
    wanted, unwanted = sub.get("titleInclude"), sub.get("titleExclude")
    return (not wanted or has_any(title, wanted)) and not (unwanted and has_any(title, unwanted))


def fetch_subsection(sub: dict, since: datetime, seen: set[str], reddit: Reddit) -> list[Item]:
    """Alt bölümün bütün haberleri, önce öncelikli konular. seen: önceki sayılarda işlenen bağlantılar."""
    with ThreadPoolExecutor(8) as pool:
        batches = list(pool.map(lambda f: fetch_feed(f, since), sub.get("feeds", [])))
        batches += pool.map(lambda q: fetch_search(q, since), sub.get("searches", []))
    batches.append(reddit.fetch(sub.get("reddit", []), since))
    items, urls = [], set(seen)
    for item in (i for batch in batches for i in batch):
        if item.url in urls or not _title_fits(item.title, sub):
            continue
        urls.add(item.url)
        for topic in sub.get("focus", []):
            if has_any(f"{item.title} {item.text[:300]}", topic["keywords"]):
                item.focus = topic["label"]
        items.append(item)
    items.sort(key=lambda i: (bool(i.focus), not i.is_search, i.published), reverse=True)
    readable = [i for i in items if not i.is_search and not i.source.startswith("r/")]
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(read_page, _spread(readable)[:MAX_FULL_TEXT]))
    log.info("%s: %d haber toplandı", sub["title"], len(items))
    return items


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    sys.stdout.reconfigure(encoding="utf-8")
    wanted = sys.argv[1] if len(sys.argv) > 1 else "nba"
    for section in load_sections():
        for subsection in section["subsections"]:
            if subsection["id"] == wanted:
                for found in fetch_subsection(subsection, datetime.now(TZ) - timedelta(hours=24), set(), Reddit()):
                    print(f"{found.published:%d.%m %H:%M} [{found.focus or '-'}] {found.source}: {found.title} "
                          f"({len(found.text)} kr{', görsel' if found.image else ''})")
