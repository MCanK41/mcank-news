extends Control
## Bölüm sayfası: üstte sabit bölüm ve alt bölüm sekmeleri, altında skor şeridi ve haber akışı.
## Sekmeler arasında sağa sola kaydırarak da geçilir.

signal article_requested(section_id: String, subsection_id: String, article_id: String)

const BIG := preload("res://scenes/BigStory.tscn")
const ROW := preload("res://scenes/StoryRow.tscn")
const MATCH := preload("res://scenes/MatchCard.tscn")
const TEAM := preload("res://scenes/TeamCard.tscn")
## Akışta her kaç haberde bir geniş kart gösterilir.
const BIG_EVERY := 6

var section_id := ""
var subsection_id := ""

@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List


func _ready() -> void:
	%MarkAll.pressed.connect(_mark_all_read)
	%Swipe.swiped.connect(_change_tab)
	ReadState.changed.connect(_update_footer)


## Açık sayı ya da ayarlar değişince çağrılır; seçili sekmeyi mümkünse korur.
func refresh() -> void:
	show_section(section_id, subsection_id)


func show_section(new_section_id: String, new_subsection_id := "") -> void:
	var sections := IssueStore.visible_sections()
	for part: Control in [%Footer, %SubScroll, %MatchScroll, %Team, %Summary]:
		part.visible = not sections.is_empty()
	%Empty.visible = sections.is_empty()
	for row: Node in [%SectionTabs, %SubTabs, %Matches, %Team, _list]:
		_clear(row)
	if sections.is_empty():
		return
	var section := _find(sections, new_section_id)
	var subsection := _find(section["subsections"], new_subsection_id)
	section_id = section["id"]
	subsection_id = subsection["id"]
	_fill_tabs(%SectionTabs, sections, section_id, "SectionTab", func(id: String) -> void: show_section(id))
	_fill_tabs(%SubTabs, section["subsections"], subsection_id, "SubTab",
		func(id: String) -> void: show_section(section_id, id))
	%SubScroll.visible = section["subsections"].size() > 1
	%Summary.text = section["summary"]
	%Summary.visible = subsection == section["subsections"][0] and not section["summary"].is_empty()
	%MarkAll.theme_type_variation = ThemeManager.section_variation("TextButton", section_id)
	_fill_matches(subsection["matches"])
	_fill_list(subsection["articles"])
	_scroll.scroll_vertical = 0


func _find(items: Array, id: String) -> Dictionary:
	for item: Dictionary in items:
		if item["id"] == id:
			return item
	return items[0]


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _fill_tabs(row: HBoxContainer, items: Array, active: String, style: String, on_pick: Callable) -> void:
	for item: Dictionary in items:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.text = item["title"]
		tab.theme_type_variation = ThemeManager.section_variation(style, section_id)
		tab.custom_minimum_size = Vector2(ThemeManager.TOUCH, ThemeManager.TOUCH)
		tab.mouse_filter = Control.MOUSE_FILTER_PASS
		tab.set_pressed_no_signal(item["id"] == active)
		tab.pressed.connect(on_pick.bind(item["id"]))
		row.add_child(tab)
		if item["id"] == active:
			_reveal_tab(tab)


func _reveal_tab(tab: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(tab) and tab.is_inside_tree():
		(tab.get_node("../../..") as ScrollContainer).ensure_control_visible(tab)


func _fill_matches(matches: Array) -> void:
	%MatchScroll.visible = not matches.is_empty()
	for game: Dictionary in matches:
		var card := MATCH.instantiate()
		%Matches.add_child(card)
		card.setup(game)
	for team: Dictionary in IssueStore.current["teams"]:
		if team["section"] == section_id and team["subsection"] == subsection_id:
			var card := TEAM.instantiate()
			%Team.add_child(card)
			card.setup(team)
	%Team.visible = %Team.get_child_count() > 0


func _fill_list(articles: Array) -> void:
	var issue_id: String = IssueStore.current["id"]
	for i in articles.size():
		var article: Dictionary = articles[i]
		var is_big: bool = i % BIG_EVERY == 0 and not article["image"].is_empty()
		var card := (BIG if is_big else ROW).instantiate()
		_list.add_child(card)
		card.setup(article, section_id, ReadState.is_read(issue_id, article["id"]))
		card.tapped.connect(article_requested.emit.bind(section_id, subsection_id, article["id"]))
	_update_footer()


func _articles() -> Array:
	var sections := IssueStore.visible_sections()
	if sections.is_empty():
		return []
	return _find(_find(sections, section_id)["subsections"], subsection_id)["articles"]


func _update_footer() -> void:
	if _list.get_child_count() == 0:
		return
	var unread := ReadState.unread_count(IssueStore.current["id"], _articles())
	%EndText.text = "Bu bölümü bitirdin" if unread == 0 else "%d okunmamış haber kaldı" % unread
	%MarkAll.visible = unread > 0


func _mark_all_read() -> void:
	var ids: PackedStringArray = []
	for article: Dictionary in _articles():
		ids.append(article["id"])
	ReadState.mark_read(IssueStore.current["id"], ids)


func _change_tab(step: int) -> void:
	var sections := IssueStore.visible_sections()
	if sections.is_empty():
		return
	var subsections: Array = _find(sections, section_id)["subsections"]
	var next := subsections.find(_find(subsections, subsection_id)) + step
	if next >= 0 and next < subsections.size():
		show_section(section_id, subsections[next]["id"])
		SwipeDetector.slide_in(_scroll, step)
