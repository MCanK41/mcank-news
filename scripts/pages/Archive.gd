extends Control
## Arşiv: telefonda kayıtlı son 7 sayı. İnternetsiz açılır.

signal issue_opened

const ROW := preload("res://scenes/ArchiveRow.tscn")


func _ready() -> void:
	IssueStore.index_changed.connect(func() -> void:
		if is_visible_in_tree():
			refresh())


func refresh() -> void:
	for child in %Rows.get_children():
		%Rows.remove_child(child)
		child.queue_free()
	%Empty.visible = IssueStore.index.is_empty()
	for entry in IssueStore.index:
		var row := ROW.instantiate()
		%Rows.add_child(row)
		row.setup(entry, entry["id"] == IssueStore.current.get("id"), entry["id"] == IssueStore.latest_id)
		row.tapped.connect(_open.bind(entry["id"]))


func _open(issue_id: String) -> void:
	if IssueStore.open_issue(issue_id):
		issue_opened.emit()
