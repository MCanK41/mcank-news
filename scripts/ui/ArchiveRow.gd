extends PanelContainer
## Arşivdeki tek sayı satırı.

signal tapped


func _ready() -> void:
	%Tap.tapped.connect(tapped.emit)


func setup(entry: Dictionary, is_current: bool, is_latest: bool) -> void:
	%Title.text = TrText.edition_name(entry["edition"])
	%Date.text = "%s · No. %d" % [TrText.day(entry["publishedAt"]), entry["number"]]
	%State.text = "Açık" if is_current else ("Güncel" if is_latest else "")
