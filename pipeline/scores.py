"""Maç sonuçları, puan durumu ve takım kartları. ESPN'in anahtarsız JSON uçlarını okur.

Rakamlar yapay zekadan geçmez. Uç değişir ya da yanıt vermezse o parça sayıdan düşer.
Tek başına deneme:  python scores.py
"""
from __future__ import annotations

import json
import logging
import sys
from datetime import datetime, timedelta

from fetch import TZ, get

API = "https://site.api.espn.com/apis/site/v2/sports"
STANDINGS = "https://site.api.espn.com/apis/v2/sports"
ATHLETE = "https://site.web.api.espn.com/apis/common/v3/sports/basketball/nba/athletes"
SENGUN_ID, ROCKETS_ID, GALATASARAY_ID = "4871144", "10", "432"
SOCCER = [("tur.1", "Süper Lig"), ("uefa.champions", "Şampiyonlar Ligi"), ("uefa.europa", "Avrupa Ligi"),
          ("eng.1", "Premier Lig"), ("esp.1", "La Liga"), ("ita.1", "Serie A"), ("ger.1", "Bundesliga")]
LEAGUE_NAMES = {"Turkish Super Lig": "Süper Lig", "UEFA Champions League": "Şampiyonlar Ligi",
                "UEFA Europa League": "Avrupa Ligi", "Turkish Cup": "Türkiye Kupası",
                "Club Friendly": "Hazırlık maçı"}
# ESPN Türk kulüplerini Türkçe harfsiz yazıyor.
TURKISH_NAMES = {"Eyupspor": "Eyüpspor", "Kasimpasa": "Kasımpaşa", "Besiktas": "Beşiktaş", "Fenerbahce": "Fenerbahçe",
                 "Caykur Rizespor": "Rizespor", "Rizespor": "Rizespor", "Istanbul Basaksehir": "Başakşehir",
                 "Basaksehir": "Başakşehir", "Goztepe": "Göztepe", "Genclerbirligi": "Gençlerbirliği",
                 "Gaziantep FK": "Gaziantep", "Erzurum": "Erzurumspor"}
log = logging.getLogger("scores")


def _json(url: str) -> dict:
    return get(url).json()


def _when(iso: str) -> datetime:
    return datetime.fromisoformat(iso.replace("Z", "+00:00")).astimezone(TZ)


def _side(competitor: dict) -> dict:
    team = competitor["team"]
    logo = team.get("logo") or next((l["href"] for l in team.get("logos", [])), "")
    score = competitor.get("score")
    name = team.get("shortDisplayName") or team["displayName"]
    return {"name": TURKISH_NAMES.get(name, name), "logo": logo,
            "score": score.get("displayValue", "") if isinstance(score, dict) else str(score or ""),
            "winner": bool(competitor.get("winner"))}


def _match(event: dict, league: str, focus_id: str = "") -> dict:
    competition = event["competitions"][0]
    state = (competition.get("status") or event["status"])["type"]["state"]  # pre | in | post
    sides = {c["homeAway"]: c for c in competition["competitors"]}
    home, away = _side(sides["home"]), _side(sides["away"])
    if state == "pre":
        home["score"] = away["score"] = ""
    return {"id": event["id"], "league": league, "state": state, "time": _when(event["date"]).isoformat(),
            "home": home, "away": away,
            "focus": any(c["team"]["id"] == focus_id for c in competition["competitors"])}


def _days() -> list[str]:
    """Gece maçları için dün, bugün ve yarın (ESPN günleri ABD saatine göredir)."""
    today = datetime.now(TZ).date()
    return [(today + timedelta(days=d)).strftime("%Y%m%d") for d in (-1, 0, 1)]


def _scoreboard(path: str, league: str, focus_id: str, hours_back: int, hours_ahead: int) -> list[dict]:
    now = datetime.now(TZ)
    matches = {}
    for day in _days():
        for event in _json(f"{API}/{path}/scoreboard?dates={day}").get("events", []):
            if now - timedelta(hours=hours_back) <= _when(event["date"]) <= now + timedelta(hours=hours_ahead):
                matches[event["id"]] = _match(event, league, focus_id)
    return sorted(matches.values(), key=lambda m: (not m["focus"], m["state"] == "pre", m["time"]))


def nba_matches() -> list[dict]:
    return _scoreboard("basketball/nba", "NBA", ROCKETS_ID, 26, 14)


def soccer_matches() -> list[dict]:
    matches = []
    for code, name in SOCCER:
        try:
            matches += _scoreboard(f"soccer/{code}", name, GALATASARAY_ID, 20, 14)
        except Exception as error:
            log.warning("Skor alınamadı (%s): %s", name, error)
    return sorted(matches, key=lambda m: not m["focus"])


def ufc_matches() -> list[dict]:
    """Son ya da sıradaki UFC gecesinin ana kartı."""
    now = datetime.now(TZ)
    fights = []
    for event in _json(f"{API}/mma/ufc/scoreboard").get("events", []):
        if not now - timedelta(days=2) <= _when(event["date"]) <= now + timedelta(days=3):
            continue
        for fight in reversed(event["competitions"][-6:]):
            if len(fight["competitors"]) != 2:
                continue
            first, second = (
                {"name": c["athlete"]["displayName"], "logo": (c["athlete"].get("flag") or {}).get("href", ""),
                 "score": "Kazandı" if c.get("winner") else "", "winner": bool(c.get("winner"))}
                for c in fight["competitors"])
            fights.append({"id": fight["id"], "league": event["name"], "state": fight["status"]["type"]["state"],
                           "time": _when(fight.get("date") or event["date"]).isoformat(),
                           "home": first, "away": second, "focus": False})
    return fights


def _last_and_next(events: list[dict], focus_id: str, league: str = "") -> tuple[dict | None, dict | None]:
    matches = []
    for event in events:
        name = league or event.get("league", {}).get("name", "")
        matches.append(_match(event, LEAGUE_NAMES.get(name, name), focus_id))
    played = [m for m in matches if m["state"] == "post"]
    coming = [m for m in matches if m["state"] != "post"]
    return (max(played, key=lambda m: m["time"], default=None),
            min(coming, key=lambda m: m["time"], default=None))


def _player_card(event_id: str) -> dict | None:
    """Şengün'ün verilen maçtaki istatistikleri ve sezon ortalaması."""
    card: dict = {"name": "Alperen Şengün", "game": [], "season": [],
                  "photo": f"https://a.espncdn.com/i/headshots/nba/players/full/{SENGUN_ID}.png"}
    overview = _json(f"{ATHLETE}/{SENGUN_ID}/overview")["statistics"]
    season = next((s for s in overview["splits"] if s["displayName"] == "Regular Season"), None)
    if season:
        average = dict(zip(overview["names"], season["stats"]))
        card["season"] = [["Sayı", average["avgPoints"]], ["Ribaund", average["avgRebounds"]],
                          ["Asist", average["avgAssists"]], ["Şut", "%" + average["fieldGoalPct"]]]
    for team in _json(f"{API}/basketball/nba/summary?event={event_id}")["boxscore"].get("players", []):
        table = team["statistics"][0]
        for row in table["athletes"]:
            if row["athlete"]["id"] == SENGUN_ID and row.get("stats"):
                stats = dict(zip(table["names"], row["stats"]))
                card["game"] = [["Sayı", stats["PTS"]], ["Ribaund", stats["REB"]], ["Asist", stats["AST"]],
                                ["Şut", stats["FG"]], ["Üçlük", stats["3PT"]], ["Top çalma", stats["STL"]],
                                ["Blok", stats["BLK"]], ["+/-", stats["+/-"]]]
    return card if card["game"] or card["season"] else None


def rockets() -> dict:
    events = _json(f"{API}/basketball/nba/teams/hou/schedule")["events"]
    last, upcoming = _last_and_next(events, ROCKETS_ID, "NBA")
    card = {"id": "rockets", "name": "Houston Rockets", "section": "spor", "subsection": "nba", "standing": "",
            "logo": "https://a.espncdn.com/i/teamlogos/nba/500/hou.png", "last": last, "next": upcoming}
    for conference in _json(f"{STANDINGS}/basketball/nba/standings")["children"]:
        for entry in conference["standings"]["entries"]:
            if entry["team"]["id"] == ROCKETS_ID:
                stats = {s["name"]: s.get("displayValue", "") for s in entry["stats"]}
                side = "Batı" if "West" in conference["name"] else "Doğu"
                card["standing"] = f"{side} {stats['playoffSeed']}. sıra · {stats['overall']}"
    if last:
        card["player"] = _player_card(last["id"])
    return card


def galatasaray() -> dict:
    base = f"{API}/soccer/all/teams/{GALATASARAY_ID}/schedule"
    last, _ = _last_and_next(_json(base).get("events", []), GALATASARAY_ID)
    _, upcoming = _last_and_next(_json(base + "?fixture=true").get("events", []), GALATASARAY_ID)
    card = {"id": "galatasaray", "name": "Galatasaray", "section": "spor", "subsection": "futbol", "standing": "",
            "logo": f"https://a.espncdn.com/i/teamlogos/soccer/500/{GALATASARAY_ID}.png",
            "last": last, "next": upcoming}
    for entry in _json(f"{STANDINGS}/soccer/tur.1/standings")["children"][0]["standings"]["entries"]:
        if entry["team"]["id"] == GALATASARAY_ID:
            stats = {s["name"]: s.get("displayValue", "") for s in entry["stats"]}
            card["standing"] = f"Süper Lig {stats['rank']}. sıra · {stats['points']} puan"
    return card


def _safely(fetcher, fallback):
    try:
        return fetcher()
    except Exception as error:  # resmi olmayan uç: biçim değişirse sayı yine çıksın
        log.warning("SKOR HATASI %s: %r", fetcher.__name__, error)
        return fallback


def matches_for(kind: str) -> list[dict]:
    fetchers = {"nba": nba_matches, "futbol": soccer_matches, "ufc": ufc_matches}
    return _safely(fetchers[kind], []) if kind in fetchers else []


def team_cards() -> list[dict]:
    return [card for card in (_safely(rockets, None), _safely(galatasaray, None)) if card]


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    sys.stdout.reconfigure(encoding="utf-8")
    print(json.dumps(team_cards(), ensure_ascii=False))
    for sport in ("nba", "futbol", "ufc"):
        for m in matches_for(sport):
            print(f"{m['league']}: {m['home']['name']} {m['home']['score']} - {m['away']['score']} "
                  f"{m['away']['name']} [{m['state']}] {m['time'][5:16]}")
