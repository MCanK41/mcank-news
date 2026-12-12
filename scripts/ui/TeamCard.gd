extends PanelContainer
## Takım kartı: son maç, sıradaki maç, puan durumu; Rockets'ta Şengün'ün maç istatistikleri.

signal tapped


func _ready() -> void:
	%Tap.tapped.connect(tapped.emit)


func setup(team: Dictionary) -> void:
	%Logo.show_url(team["logo"])
	%Name.text = team["name"]
	%Standing.text = team["standing"]
	%Standing.visible = not team["standing"].is_empty()
	_fill_last(team["last"])
	_fill_next(team["next"])
	_fill_player(team["player"])


func _fill_last(last: Dictionary) -> void:
	%Last.visible = not last.is_empty()
	if last.is_empty():
		return
	%HomeLogo.show_url(last["home"]["logo"])
	%HomeName.text = last["home"]["name"]
	%AwayLogo.show_url(last["away"]["logo"])
	%AwayName.text = last["away"]["name"]
	%Score.text = "%s - %s" % [last["home"]["score"], last["away"]["score"]]
	%LastInfo.text = "%s · %s" % [last["league"], TrText.short_day(last["time"])]


func _fill_next(next: Dictionary) -> void:
	%Next.visible = not next.is_empty()
	%NextLine.visible = %Next.visible
	if next.is_empty():
		return
	var label := "Şu an oynanıyor" if next["state"] == "in" else "Sıradaki maç"
	%Next.text = "%s: %s - %s\n%s, %s · %s" % [label, next["home"]["name"], next["away"]["name"],
		TrText.short_day(next["time"]), TrText.clock(next["time"]), next["league"]]


func _fill_player(player: Dictionary) -> void:
	%Player.visible = not player.is_empty()
	if player.is_empty():
		return
	%Photo.show_url(player["photo"])
	%PlayerName.text = player["name"] + (" · son maç" if not player["game"].is_empty() else "")
	var season: PackedStringArray = []
	for pair: Array in player["season"]:
		season.append("%s %s" % [pair[1], str(pair[0]).to_lower()])
	%Season.text = "Sezon: " + " · ".join(season) if not season.is_empty() else ""
	for pair: Array in player["game"]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(_centered(str(pair[1]), "StatValue"))
		cell.add_child(_centered(str(pair[0]), "StatLabel"))
		%Stats.add_child(cell)


func _centered(text: String, style: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
