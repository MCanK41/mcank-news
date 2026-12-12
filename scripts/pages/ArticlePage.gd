extends PanelContainer
## Tam ekran haber: görsel, ayrıntılı metin, öne çıkan bilgiler, "Ne diyorlar?", kaynak.
## Sağa sola kaydırınca aynı alt bölümdeki önceki ve sonraki habere geçer.

signal closed

const NEXT := preload("res://scenes/StoryRow.tscn")
const SENTIMENTS := {"olumlu": "Olumlu", "karışık": "Karisik", "olumsuz": "Olumsuz"}

var _section: Dictionary = {}
var _subsection: Dictionary = {}
var _at := 0

@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	%Back.pressed.connect(closed.emit)
	%Open.pressed.connect(_open_source)
	%Source.pressed.connect(_open_source)
	%Swipe.swiped.connect(_step)


func show_article(section: Dictionary, subsection: Dictionary, article_id: String) -> void:
	_section = section
	_subsection = subsection
	_at = 0
	for i in subsection["articles"].size():
		if subsection["articles"][i]["id"] == article_id:
			_at = i
	_fill()


func current_article() -> Dictionary:
	return _subsection["articles"][_at]


func _step(step: int) -> void:
	var next := _at + step
	if next < 0 or next >= _subsection["articles"].size():
		return
	_at = next
	_fill()
	SwipeDetector.slide_in(_scroll, step)


func _fill() -> void:
	var article := current_article()
	ReadState.mark_read(IssueStore.current["id"], [article["id"]])
	_scroll.scroll_vertical = 0
	%Position.text = "%s · %d / %d" % [_subsection["title"], _at + 1, _subsection["articles"].size()]
	%Image.visible = not article["image"].is_empty()
	%Image.show_url(article["image"])
	%Kicker.text = article["focus"] if not article["focus"].is_empty() else _section["title"]
	%Kicker.theme_type_variation = ThemeManager.section_variation("Kicker", _section["id"])
	%Title.text = article["title"]
	%Meta.text = "%s · %s, %s · %d dk okuma" % [article["source"]["name"], TrText.short_day(article["publishedAt"]),
		TrText.clock(article["publishedAt"]), article["readMinutes"]]
	%Excerpt.visible = article["summaryFailed"]
	_fill_texts(article)
	_fill_community(article["community"])
	_fill_sources(article)
	_fill_next()


func _fill_texts(article: Dictionary) -> void:
	var body: String = article["long"]
	# Alıntı kipinde kısa özet zaten metnin girişidir, iki kez yazılmaz.
	%Short.visible = not body.begins_with(article["short"])
	%Short.text = article["short"]
	_clear(%Paragraphs)
	for paragraph in body.split("\n", false):
		if not paragraph.strip_edges().is_empty():
			%Paragraphs.add_child(_text(paragraph.strip_edges(), "Body"))
	_clear(%Points)
	%PointsBox.visible = not article["points"].is_empty()
	for point: String in article["points"]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		var dot := Label.new()
		dot.text = "•"
		dot.theme_type_variation = ThemeManager.section_variation("Kicker", _section["id"])
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		row.add_child(_text(point, "Point"))
		%Points.add_child(row)


func _fill_community(community: Dictionary) -> void:
	%Community.visible = not community.is_empty()
	if community.is_empty():
		return
	%CommunityText.text = community["summary"]
	%CommunityFrom.text = community["from"]
	%Sentiment.text = str(community["sentiment"]).capitalize()
	%Sentiment.theme_type_variation = SENTIMENTS.get(community["sentiment"], "Karisik")


func _fill_sources(article: Dictionary) -> void:
	var has_link := _is_web(article["source"]["url"])
	%Source.visible = has_link
	%Open.disabled = not has_link
	%Source.text = "%s sitesinde aç" % article["source"]["name"]
	_clear(%Others)
	%Others.visible = not article["otherSources"].is_empty()
	for source: Dictionary in article["otherSources"]:
		if not _is_web(source["url"]):
			continue
		var button := Button.new()
		button.text = source["name"]
		button.custom_minimum_size.y = ThemeManager.TOUCH
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.pressed.connect(func() -> void: OS.shell_open(source["url"]))
		%Others.add_child(button)


func _fill_next() -> void:
	_clear(%NextSlot)
	%NextBox.visible = _at + 1 < _subsection["articles"].size()
	if not %NextBox.visible:
		return
	var article: Dictionary = _subsection["articles"][_at + 1]
	var card := NEXT.instantiate()
	%NextSlot.add_child(card)
	card.setup(article, _section["id"], ReadState.is_read(IssueStore.current["id"], article["id"]))
	card.tapped.connect(_step.bind(1))


func _open_source() -> void:
	var url: String = current_article()["source"]["url"]
	if _is_web(url):
		OS.shell_open(url)


## Adres dışarıdan gelen veridir; yalnızca web adresleri açılır.
func _is_web(url: String) -> bool:
	return url.begins_with("https://") or url.begins_with("http://")


func _text(content: String, style: StringName) -> Label:
	var label := Label.new()
	label.text = content
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
