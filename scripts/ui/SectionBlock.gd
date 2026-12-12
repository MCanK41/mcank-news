extends VBoxContainer
## Ana sayfadaki bölüm: başlık, okunmamış sayısı ve öne çıkan haberler.

signal more_requested
signal article_requested(subsection_id: String, article_id: String)

const BIG := preload("res://scenes/BigStory.tscn")
const ROW := preload("res://scenes/StoryRow.tscn")
const STORY_COUNT := 5

var _section: Dictionary = {}
var _issue_id := ""


func _ready() -> void:
	%More.pressed.connect(more_requested.emit)
	ReadState.changed.connect(_update_unread)


## skip: yukarıda zaten gösterilen haberlerin id'leri.
func setup(section: Dictionary, issue_id: String, skip: PackedStringArray) -> void:
	%Title.text = section["title"]
	_section = section
	_issue_id = issue_id
	_update_unread()
	%More.theme_type_variation = ThemeManager.section_variation("TextButton", section["id"])
	for entry: Dictionary in _pick(section, skip):
		var article: Dictionary = entry["article"]
		var is_big: bool = %Stories.get_child_count() == 0 and not article["image"].is_empty()
		var card := (BIG if is_big else ROW).instantiate()
		%Stories.add_child(card)
		card.setup(article, section["id"], ReadState.is_read(issue_id, article["id"]), entry["subsection"]["title"])
		card.tapped.connect(article_requested.emit.bind(entry["subsection"]["id"], article["id"]))


func _update_unread() -> void:
	var unread := ReadState.unread_count(_issue_id, IssueStore.articles_in(_section))
	%More.text = "%d yeni  ›" % unread if unread > 0 else "Bitti  ›"


## Alt bölümlerden sırayla birer haber alır; tek alt bölüm bütün yeri kaplamasın.
func _pick(section: Dictionary, skip: PackedStringArray) -> Array[Dictionary]:
	var queues: Array = section["subsections"].map(func(subsection: Dictionary) -> Array:
		return subsection["articles"].filter(func(a: Dictionary) -> bool: return not skip.has(a["id"])))
	var picked: Array[Dictionary] = []
	while picked.size() < STORY_COUNT and queues.any(func(q: Array) -> bool: return not q.is_empty()):
		for i in queues.size():
			if not queues[i].is_empty() and picked.size() < STORY_COUNT:
				picked.append({"article": queues[i].pop_front(), "subsection": section["subsections"][i]})
	return picked
