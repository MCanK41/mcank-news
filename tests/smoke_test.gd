extends Control
## Uçtan uca duman testi. Uygulamayı açar, gezinir, sonucu kontrol eder.
## Çalıştırma:  godot --path . res://tests/SmokeTest.tscn -- --sample
##   ya da gerçek sayıyla:  ... -- --url=res://public/issues/ [--shots=<klasör>]
## --shots verilirse (pencereli modda) her ekranın görüntüsünü kaydeder.

const MAIN := preload("res://scenes/Main.tscn")

var _main: Control
var _shots := ""
var _failed := 0


func _ready() -> void:
	var url := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--url="):
			url = arg.trim_prefix("--url=")
	print("user:// = ", OS.get_user_data_dir())
	OS.low_processor_usage_mode = false  # yoksa çizilecek şey olmayınca frame_post_draw gelmez
	# Gerçek fare teste karışmasın.
	get_window().position = Vector2i(-4000, 0)
	_main = MAIN.instantiate()
	add_child(_main)
	AppSettings.set_theme_mode("gunduz")
	await _frames(5)
	if url.is_empty():
		await _test_sample()
	else:
		await _test_download(url)
	print("SONUÇ: %s" % ("TAMAM" if _failed == 0 else "%d HATA" % _failed))
	get_tree().quit(_failed)


func _test_sample() -> void:
	_check(IssueStore.is_sample, "örnek sayı açıldı")
	_check(TrText.upper("iyi ışık") == "İYİ IŞIK", "Türkçe büyük harf")
	_check(TrText.to_unix("2026-12-13T07:00:00+03:00") == 1797134400, "saat dilimi")
	_check(TrText.clock("2026-12-12T22:18+03:00") == "22:18" and TrText.clock("2026-12-12T19:18:00Z") == "22:18", "saniyesiz ve UTC saat")
	var front: Control = _main.get_node("%FrontPage")
	_check(front.get_node("%Headlines").get_child_count() == 3, "3 manşet")
	_check(front.get_node("%Sections").get_child_count() == 4, "4 bölüm")

	# Manşet → haber → sonraki haber → geri
	await _tap(front.get_node("%Headlines").get_child(0))
	var article: Control = _main.get_node("%ArticlePage")
	_check(article.visible and article.current_article()["id"] == "a001", "manşete dokununca haber açıldı")
	_check(ReadState.is_read(IssueStore.current["id"], "a001"), "haber okundu sayıldı")
	await _drag(Vector2(330, 500), Vector2(90, 510))
	_check(article.current_article()["id"] == "a002", "sola kaydırma sonraki habere geçti")
	await _drag(Vector2(90, 500), Vector2(330, 510))
	_check(article.current_article()["id"] == "a001", "sağa kaydırma geri döndü")
	await _drag(Vector2(200, 650), Vector2(205, 350))
	_check(article.current_article()["id"] == "a001" and article.get_node("%Scroll").scroll_vertical > 50, "dikey kaydırma metni oynattı")
	await _tap(article.get_node("%Back"))
	_check(not article.visible, "geri düğmesi haberi kapattı")

	# Bölümler: sekme kaydırma ve bitirme
	await _tap(_main.get_node("%NavSections"))
	var section: Control = _main.get_node("%SectionPage")
	section.show_section("spor")
	await _frames(3)
	await _drag(Vector2(330, 600), Vector2(90, 610))
	_check(section.subsection_id == "nba", "sola kaydırma NBA'ya geçti")
	section.get_node("%MarkAll").pressed.emit()
	_check(section.get_node("%EndText").text == "Bu bölümü bitirdin", "bölüm bitti yazısı")

	await _tap(_main.get_node("%NavArchive"))
	_check(_main.get_node("%Archive").visible, "arşiv açıldı")
	await _tap(_main.get_node("%NavSettings"))
	_check(_main.get_node("%SettingsPage").visible, "ayarlar açıldı")
	AppSettings.set_section_enabled("spor", false)
	_main.show_page(0)
	_check(front.get_node("%Sections").get_child_count() == 3, "kapalı bölüm gizlendi")
	_check(IssueStore.headlines().all(func(e: Dictionary) -> bool: return e["section"]["id"] != "spor"), "kapalı bölüm manşetten düştü")
	AppSettings.set_section_enabled("spor", true)


func _test_download(url: String) -> void:
	IssueStore.base_url = url
	await IssueStore.refresh()
	_check(not IssueStore.is_sample, "gerçek sayı açıldı: %s" % IssueStore.current.get("id"))
	_main.show_page(0)
	await get_tree().create_timer(8.0 if not _shots.is_empty() else 0.5).timeout
	await _shot_tour()
	if IssueStore.index.size() > 1:
		_check(IssueStore.open_issue(IssueStore.index[1]["id"]) and IssueStore.is_archive_view(), "arşivden sayı açıldı")
		IssueStore.open_latest()
	# İnternetsiz: kayıtlı sayı ekranda kalır
	IssueStore.base_url = "http://127.0.0.1:9/"
	await IssueStore.refresh()
	_check(not IssueStore.current.is_empty() and not IssueStore.is_sample, "internetsiz kayıtlı sayı duruyor")


func _shot_tour() -> void:
	var front: Control = _main.get_node("%FrontPage")
	for i in 4:
		front.get_node("%Scroll").scroll_vertical = i * 780
		await _shot("%02d-bugun" % (i + 1))
	var section: Control = _main.get_node("%SectionPage")
	_main.show_page(1)
	for id: String in ["nba", "futbol"]:
		section.show_section("spor", id)
		await get_tree().create_timer(4.0 if not _shots.is_empty() else 0.1).timeout
		await _shot("05-" + id)
	section.get_node("%Scroll").scroll_vertical = 700
	await _shot("06-futbol-akis")
	var spor: Dictionary = IssueStore.visible_sections()[0]
	_main.open_article("spor", "futbol", spor["subsections"].filter(
		func(s: Dictionary) -> bool: return s["id"] == "futbol")[0]["articles"][0]["id"])
	await _shot("07-haber")
	_main.get_node("%ArticlePage/%Scroll").scroll_vertical = 100000
	await _shot("08-haber-alt")
	_main.close_article()
	_main.show_page(2)
	await _shot("09-arsiv")
	_main.show_page(3)
	await _shot("10-ayarlar")
	AppSettings.set_theme_mode("gece")
	_main.show_page(0)
	front.scroll_to_top()
	await _shot("11-gece")
	_main.show_page(1)
	section.show_section("spor", "nba")
	await _shot("12-gece-nba")


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "HATA", what])
	if not ok:
		_failed += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await get_tree().create_timer(0.35).timeout
	if _shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(shot_name + ".png"))


func _tap(target: Control) -> void:
	var at := target.get_global_rect().get_center()
	await _touch(at, true)
	await _touch(at, false)


func _drag(from: Vector2, to: Vector2) -> void:
	await _touch(from, true)
	var previous := from
	for i in range(1, 11):
		var at := from.lerp(to, i / 10.0)
		var move := InputEventScreenDrag.new()
		move.position = _to_window(at)
		move.relative = _to_window(at) - _to_window(previous)
		Input.parse_input_event(move)
		previous = at
		await _frames(1)
	await _touch(to, false)


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = _to_window(at)
	event.pressed = pressed
	Input.parse_input_event(event)
	await _frames(3)


## Input.parse_input_event pencere pikseli bekler, kontrollerin konumu mantıksal birimdir.
func _to_window(at: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * at
