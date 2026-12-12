extends Control
## Bugün sayfası: karşılama, manşetler, editör notu, sana özel haberler, takımların, bölümler.

signal section_requested(section_id: String, subsection_id: String)
signal article_requested(section_id: String, subsection_id: String, article_id: String)

const HERO := preload("res://scenes/HeroCard.tscn")
const ROW := preload("res://scenes/StoryRow.tscn")
const TILE := preload("res://scenes/StoryTile.tscn")
const TEAM := preload("res://scenes/TeamCard.tscn")
const BLOCK := preload("res://scenes/SectionBlock.tscn")
const FOCUS_COUNT := 10

@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	%Refresh.pressed.connect(IssueStore.refresh)
	%BackToLatest.pressed.connect(IssueStore.open_latest)
	IssueStore.loading_changed.connect(_on_loading_changed)
	_on_loading_changed(IssueStore.is_loading)


func refresh() -> void:
	var issue := IssueStore.current
	if issue.is_empty():
		return
	%Edition.text = "%s\n%s" % [TrText.day(issue["publishedAt"]),
		"%s · No. %d" % [TrText.edition_name(issue["edition"]), issue["number"]]]
	%ArchiveNotice.visible = IssueStore.is_archive_view()
	%SampleNotice.visible = IssueStore.is_sample
	_fill_greeting(issue)
	var shown := _fill_headlines(issue["id"])
	shown.append_array(_fill_focus(issue["id"], shown))
	_fill_teams(issue["teams"])
	_fill_sections(issue["id"], shown)
	%EndText.text = "Sayının sonu. Sıradaki sayı %s'de." % TrText.minutes_clock(
		AppSettings.morning_minutes if issue["edition"] == "aksam" else AppSettings.evening_minutes)


func scroll_to_top() -> void:
	_scroll.scroll_vertical = 0


func _on_loading_changed(loading: bool) -> void:
	%Refresh.disabled = loading


## "Günaydın, Can. Kahven hazırsa başlayalım." -> büyük selam + küçük devam cümlesi.
func _fill_greeting(issue: Dictionary) -> void:
	var fallback := "İyi akşamlar, Can." if issue["edition"] == "aksam" else "Günaydın, Can."
	var greeting: String = issue["greeting"] if not issue["greeting"].is_empty() else fallback
	var cut := greeting.find(". ")
	%Greeting.text = greeting.trim_suffix(".") if cut < 0 else greeting.left(cut)
	%GreetingLine.text = "" if cut < 0 else greeting.substr(cut + 2)
	%GreetingLine.visible = cut >= 0
	%EditorNote.text = issue["editorNote"]
	var count := 0
	var minutes := 0
	for section: Dictionary in IssueStore.visible_sections():
		for article: Dictionary in IssueStore.articles_in(section):
			count += 1
			minutes += article["readMinutes"]
	%IssueSize.text = "%d haber · %d dk" % [count, minutes]


func _fill_headlines(issue_id: String) -> PackedStringArray:
	_clear(%Headlines)
	var ids: PackedStringArray = []
	for entry in IssueStore.headlines():
		_add_story(%Headlines, HERO if ids.is_empty() else ROW, entry, issue_id, entry["section"]["title"])
		ids.append(entry["article"]["id"])
	return ids


## Öncelikli konular: Rockets, Galatasaray, Godot. Konular sırayla karışır.
func _fill_focus(issue_id: String, skip: PackedStringArray) -> PackedStringArray:
	_clear(%FocusRow)
	var topics: Dictionary = {}
	for entry in IssueStore.all_entries():
		var focus: String = entry["article"]["focus"]
		if not focus.is_empty() and not skip.has(entry["article"]["id"]):
			topics.get_or_add(focus, []).append(entry)
	var ids: PackedStringArray = []
	while ids.size() < FOCUS_COUNT and not topics.is_empty():
		for focus: String in topics.keys():
			var entry: Dictionary = topics[focus].pop_front()
			if ids.size() < FOCUS_COUNT:
				_add_story(%FocusRow, TILE, entry, issue_id, "")
				ids.append(entry["article"]["id"])
			if topics[focus].is_empty():
				topics.erase(focus)
	%Focus.visible = not ids.is_empty()
	return ids


func _fill_teams(teams: Array) -> void:
	_clear(%Teams)
	for team: Dictionary in teams:
		if not AppSettings.is_section_enabled(team["section"]):
			continue
		var card := TEAM.instantiate()
		%Teams.add_child(card)
		card.setup(team)
		card.tapped.connect(section_requested.emit.bind(team["section"], team["subsection"]))
	%Teams.visible = %Teams.get_child_count() > 0


func _fill_sections(issue_id: String, skip: PackedStringArray) -> void:
	_clear(%Sections)
	for section: Dictionary in IssueStore.visible_sections():
		var block := BLOCK.instantiate()
		%Sections.add_child(block)
		block.setup(section, issue_id, skip)
		block.more_requested.connect(section_requested.emit.bind(section["id"], ""))
		block.article_requested.connect(func(subsection_id: String, article_id: String) -> void:
			article_requested.emit(section["id"], subsection_id, article_id))


func _add_story(parent: Node, scene: PackedScene, entry: Dictionary, issue_id: String, label: String) -> void:
	var article: Dictionary = entry["article"]
	var card := scene.instantiate()
	parent.add_child(card)
	card.setup(article, entry["section"]["id"], ReadState.is_read(issue_id, article["id"]), label)
	card.tapped.connect(article_requested.emit.bind(entry["section"]["id"], entry["subsection"]["id"], article["id"]))


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
