extends Node
## Sayıları indirir, user://issues/ altında saklar ve uygulamaya sunar.
##
## Adres: Project Settings > mcank_news/issues_base_url
## Örnek: https://<kullanici>.github.io/mcank-news/issues/
## Adres boşken Godot'tan çalıştırılırsa bilgisayarda üretilen public/issues/ okunur.
## İkisi de yoksa res://sample içindeki örnek sayı gösterilir (--sample bunu zorlar).

signal issue_loaded
signal load_failed(message: String)
signal loading_changed(is_loading: bool)
signal index_changed

const CACHE_DIR := "user://issues"
const LOCAL_DIR := "res://public/issues/"
## Uygulamayla gelen gerçek sayı; ilk açılışta internet yoksa da okunacak haber olsun.
const BUNDLED_PATH := "res://sample/first-issue.json"
const SAMPLE_PATH := "res://sample/sample-issue.json"
const MAX_ISSUES := 7
const TIMEOUT_SECONDS := 15.0
const RETRY_SECONDS := 300

var base_url := ""
## Ekranda açık olan sayı.
var current: Dictionary = {}
## En yeni sayının id'si; current bundan farklıysa arşivden bir sayı okunuyordur.
var latest_id := ""
## Yeniden eskiye: { id, edition, number, publishedAt }
var index: Array[Dictionary] = []
var is_loading := false
var is_sample := false

var _id_pattern := RegEx.create_from_string("^[0-9a-z-]{1,40}$")
var _last_attempt := 0


func _ready() -> void:
	base_url = str(ProjectSettings.get_setting("mcank_news/issues_base_url", ""))
	if OS.has_feature("editor"):
		base_url = ""  # bilgisayarda yerel klasör, telefonda internet adresi
	var force_sample := OS.get_cmdline_user_args().has("--sample")
	if base_url.is_empty() and not force_sample and FileAccess.file_exists(LOCAL_DIR + "latest.json"):
		base_url = LOCAL_DIR
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_rebuild_index_from_cache()
	if index.is_empty() and not force_sample:
		_install_bundled()
	if index.is_empty() or force_sample:
		_show_sample()
	else:
		latest_id = index[0]["id"]
		current = _read_cached(latest_id)
	if has_address():
		refresh.call_deferred()


func has_address() -> bool:
	return not base_url.is_empty()


func is_archive_view() -> bool:
	return not is_sample and current.get("id", "") != latest_id


## En son sayıyı indirir, ardından arşivdeki eksik sayıları tamamlar.
func refresh() -> void:
	if is_loading:
		return
	if not has_address():
		load_failed.emit("Sayı adresi henüz ayarlanmadı, örnek sayı gösteriliyor." if is_sample
			else "Sayı adresi ayarlanmadı.")
		return
	_set_loading(true)
	_last_attempt = int(Time.get_unix_time_from_system())
	var issue := _clean_issue(await _fetch_json("latest.json", true))
	if issue.is_empty():
		_set_loading(false)
		load_failed.emit("Yeni sayı indirilemedi. Kayıtlı sayı gösteriliyor.")
		return
	ImageStore.retry_failed()
	var was_reading_latest := is_sample or not is_archive_view()
	var changed := is_sample or JSON.stringify(issue) != JSON.stringify(_read_cached(issue["id"]))
	_write_cached(issue)
	is_sample = false
	latest_id = issue["id"]
	if was_reading_latest:
		current = issue
	_rebuild_index_from_cache()
	if changed or not was_reading_latest:
		issue_loaded.emit()
	await _sync_archive()
	_set_loading(false)


## Uygulama öne gelince çağrılır: son sayı saatinden beri yeni sayı alınmadıysa indirir.
func refresh_if_due() -> void:
	if not has_address():
		return
	var now := int(Time.get_unix_time_from_system())
	if now - _last_attempt < RETRY_SECONDS:
		return
	var newest := TrText.to_unix(index[0]["publishedAt"]) if not index.is_empty() else 0
	if newest < _last_edition_time(now):
		refresh()


func open_issue(issue_id: String) -> bool:
	var issue := _read_cached(issue_id)
	if issue.is_empty():
		return false
	current = issue
	issue_loaded.emit()
	return true


func open_latest() -> void:
	open_issue(latest_id)


# --- Açık sayıyı okuma ---

func visible_sections() -> Array:
	return current.get("sections", []).filter(
		func(section: Dictionary) -> bool: return AppSettings.is_section_enabled(section["id"]))


static func articles_in(section: Dictionary) -> Array:
	var articles: Array = []
	for subsection: Dictionary in section["subsections"]:
		articles.append_array(subsection["articles"])
	return articles


## Açık bölümlerdeki bütün haberler: { article, section, subsection }
func all_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for section: Dictionary in visible_sections():
		for subsection: Dictionary in section["subsections"]:
			for article: Dictionary in subsection["articles"]:
				entries.append({"article": article, "section": section, "subsection": subsection})
	return entries


## Ana sayfadaki 3 manşet: { article, section, subsection }.
## Kapalı bölümden gelen manşetin yerini önem sırasındaki bir sonraki haber alır.
func headlines() -> Array[Dictionary]:
	var picked: Array = current.get("headlines", [])
	var entries := all_entries()
	for entry in entries:
		var rank := picked.find(entry["article"]["id"])
		entry["rank"] = rank if rank >= 0 else 100 - int(entry["article"]["importance"])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"])
	return entries.slice(0, 3)


# --- İndirme ve önbellek ---

func _set_loading(value: bool) -> void:
	is_loading = value
	loading_changed.emit(value)


func _install_bundled() -> void:
	if not FileAccess.file_exists(BUNDLED_PATH):
		return
	var issue := _clean_issue(_parse(FileAccess.get_file_as_string(BUNDLED_PATH)))
	if not issue.is_empty():
		_write_cached(issue)
		_rebuild_index_from_cache()


func _show_sample() -> void:
	is_sample = true
	current = _clean_issue(JSON.parse_string(FileAccess.get_file_as_string(SAMPLE_PATH)))
	latest_id = current.get("id", "")


func _fetch_json(file_name: String, bust_cache := false) -> Variant:
	var url := base_url.path_join(file_name)
	if url.begins_with("res://"):
		return _parse(FileAccess.get_file_as_string(url)) if FileAccess.file_exists(url) else null
	if bust_cache:
		url += "?t=%d" % int(Time.get_unix_time_from_system())
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT_SECONDS
	add_child(request)
	var result: Array = []
	var err := request.request(url)
	if err == OK:
		result = await request.request_completed
	request.queue_free()
	if err != OK or result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		push_warning("%s indirilemedi (%s)" % [file_name, error_string(err) if err != OK else str(result.slice(0, 2))])
		return null
	return _parse((result[3] as PackedByteArray).get_string_from_utf8())


func _sync_archive() -> void:
	var remote: Variant = await _fetch_json("index.json", true)
	if not remote is Array:
		return
	var keep: PackedStringArray = [latest_id]
	for entry: Variant in remote:
		if keep.size() >= MAX_ISSUES:
			break
		if not entry is Dictionary or not _is_valid_id(entry.get("id")) or keep.has(entry["id"]):
			continue
		var issue_id: String = entry["id"]
		if not FileAccess.file_exists(_cache_path(issue_id)):
			var issue := _clean_issue(await _fetch_json(issue_id + ".json"))
			if issue.is_empty():
				continue
			_write_cached(issue)
		keep.append(issue_id)
	_rebuild_index_from_cache()


func _rebuild_index_from_cache() -> void:
	index.clear()
	for file_name in DirAccess.get_files_at(CACHE_DIR):
		if file_name.get_extension() != "json":
			continue
		var issue := _read_cached(file_name.get_basename())
		if not issue.is_empty():
			index.append({"id": issue["id"], "edition": issue["edition"],
				"number": issue["number"], "publishedAt": issue["publishedAt"]})
	index.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return TrText.to_unix(a["publishedAt"]) > TrText.to_unix(b["publishedAt"]))
	while index.size() > MAX_ISSUES:
		DirAccess.remove_absolute(_cache_path(index.pop_back()["id"]))
	if not index.is_empty():
		ReadState.keep_only(PackedStringArray(index.map(func(e: Dictionary) -> String: return e["id"])))
	index_changed.emit()


func _cache_path(issue_id: String) -> String:
	return CACHE_DIR.path_join(issue_id + ".json")


func _read_cached(issue_id: String) -> Dictionary:
	if not _is_valid_id(issue_id) or not FileAccess.file_exists(_cache_path(issue_id)):
		return {}
	return _clean_issue(_parse(FileAccess.get_file_as_string(_cache_path(issue_id))))


## Yarım kalan yazma eski sayıyı bozmasın diye önce geçici dosyaya yazar.
func _write_cached(issue: Dictionary) -> void:
	var path := _cache_path(issue["id"])
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Sayı kaydedilemedi: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(issue))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


func _last_edition_time(now: int) -> int:
	var local := now + TrText.TURKEY_OFFSET
	var midnight := local - local % 86400
	var minutes := (local - midnight) / 60
	var edition := AppSettings.evening_minutes - 1440
	if minutes >= AppSettings.evening_minutes:
		edition = AppSettings.evening_minutes
	elif minutes >= AppSettings.morning_minutes:
		edition = AppSettings.morning_minutes
	return midnight + edition * 60 - TrText.TURKEY_OFFSET


# --- Doğrulama: ekranlar eksik alanla uğraşmasın ---

func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


func _is_valid_id(value: Variant) -> bool:
	return value is String and _id_pattern.search(value) != null


## Gelen JSON'u beklenen alanlarla yeniden kurar. Kullanılamaz durumdaysa boş döner.
func _clean_issue(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not _is_valid_id(raw.get("id")):
		return {}
	var sections: Array = []
	for section in _dicts(raw.get("sections")):
		var subsections: Array = []
		for subsection in _dicts(section.get("subsections")):
			var articles: Array = _dicts(subsection.get("articles")).map(_clean_article)
			if articles.is_empty():
				continue
			subsections.append({"id": str(subsection.get("id", "")),
				"title": str(subsection.get("title", "")), "articles": articles,
				"matches": _dicts(subsection.get("matches")).map(_clean_match)})
		if not subsections.is_empty():
			sections.append({"id": str(section.get("id", "")), "title": str(section.get("title", "")),
				"summary": str(section.get("summary", "")), "subsections": subsections})
	if sections.is_empty():
		return {}
	var headline_ids: Variant = raw.get("headlines")
	return {
		"id": raw["id"],
		"edition": "aksam" if raw.get("edition") == "aksam" else "sabah",
		"number": int(raw.get("number", 0)),
		"publishedAt": str(raw.get("publishedAt", "")),
		"greeting": str(raw.get("greeting", "")),
		"editorNote": str(raw.get("editorNote", "")),
		"headlines": headline_ids if headline_ids is Array else [],
		"teams": _dicts(raw.get("teams")).map(_clean_team),
		"sections": sections,
	}


func _dicts(value: Variant) -> Array:
	return value.filter(func(item: Variant) -> bool: return item is Dictionary) if value is Array else []


func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _strings(value: Variant) -> Array:
	return value.map(func(item: Variant) -> String: return str(item)) if value is Array else []


func _clean_source(raw: Variant) -> Dictionary:
	return {"name": str(_dict(raw).get("name", "")), "url": str(_dict(raw).get("url", ""))}


func _clean_side(raw: Variant) -> Dictionary:
	var side := _dict(raw)
	return {"name": str(side.get("name", "")), "logo": str(side.get("logo", "")),
		"score": str(side.get("score", "")), "winner": bool(side.get("winner", false))}


func _clean_match(raw: Variant) -> Dictionary:
	var game := _dict(raw)
	if game.is_empty():
		return {}
	return {"league": str(game.get("league", "")), "state": str(game.get("state", "pre")),
		"time": str(game.get("time", "")), "home": _clean_side(game.get("home")), "away": _clean_side(game.get("away"))}


func _clean_team(raw: Dictionary) -> Dictionary:
	var player := _dict(raw.get("player"))
	if not player.is_empty():
		player = {"name": str(player.get("name", "")), "photo": str(player.get("photo", "")),
			"game": _pairs(player.get("game")), "season": _pairs(player.get("season"))}
	return {"name": str(raw.get("name", "")), "logo": str(raw.get("logo", "")), "standing": str(raw.get("standing", "")),
		"section": str(raw.get("section", "")), "subsection": str(raw.get("subsection", "")),
		"last": _clean_match(raw.get("last")), "next": _clean_match(raw.get("next")), "player": player}


## [["Sayı", "21"], ...]
func _pairs(value: Variant) -> Array:
	return value.filter(func(pair: Variant) -> bool: return pair is Array and pair.size() == 2) if value is Array else []


func _clean_article(raw: Dictionary) -> Dictionary:
	var article := {
		"id": str(raw.get("id", "")),
		"title": str(raw.get("title", "")),
		"short": str(raw.get("short", "")),
		"long": str(raw.get("long", "")),
		"points": _strings(raw.get("points")),
		"image": str(raw.get("image", "")),
		"focus": str(raw.get("focus", "")),
		"publishedAt": str(raw.get("publishedAt", "")),
		"importance": int(raw.get("importance", 1)),
		"readMinutes": maxi(1, int(raw.get("readMinutes", 1))),
		"summaryFailed": bool(raw.get("summaryFailed", false)),
		"source": _clean_source(raw.get("source")),
		"otherSources": _dicts(raw.get("otherSources")).map(_clean_source),
		"community": {},
	}
	var community: Variant = raw.get("community")
	if community is Dictionary and not str(community.get("summary", "")).is_empty():
		article["community"] = {"summary": str(community["summary"]),
			"sentiment": str(community.get("sentiment", "karışık")), "from": str(community.get("from", "Reddit"))}
	return article
