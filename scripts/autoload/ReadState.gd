extends Node
## Okunan haberler. Yalnızca telefonda tutulur: user://read.json
## Haber id'leri ("a001") her sayıda baştan başladığı için sayı id'siyle birlikte saklanır.

signal changed

const PATH := "user://read.json"

## sayı id -> { haber id: true }
var _read: Dictionary = {}


func _ready() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		for issue_id: String in data:
			if data[issue_id] is Array:
				_read[issue_id] = {}
				for article_id: Variant in data[issue_id]:
					_read[issue_id][str(article_id)] = true


func is_read(issue_id: String, article_id: String) -> bool:
	return _read.has(issue_id) and _read[issue_id].has(article_id)


func mark_read(issue_id: String, article_ids: PackedStringArray) -> void:
	var added := false
	for article_id in article_ids:
		if not is_read(issue_id, article_id):
			_read.get_or_add(issue_id, {})[article_id] = true
			added = true
	if added:
		_save()
		changed.emit()


## Verilen haber listesindeki okunmamış sayısı.
func unread_count(issue_id: String, articles: Array) -> int:
	var count := 0
	for article: Dictionary in articles:
		if not is_read(issue_id, article["id"]):
			count += 1
	return count


## Arşivden düşen sayıların okundu bilgisini siler.
func keep_only(issue_ids: PackedStringArray) -> void:
	var removed := false
	for issue_id: String in _read.keys():
		if not issue_ids.has(issue_id):
			_read.erase(issue_id)
			removed = true
	if removed:
		_save()


func _save() -> void:
	var data := {}
	for issue_id: String in _read:
		data[issue_id] = _read[issue_id].keys()
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Okundu bilgisi kaydedilemedi: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data))
