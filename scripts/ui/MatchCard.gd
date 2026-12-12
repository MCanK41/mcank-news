extends PanelContainer
## Skor şeridindeki tek maç.


func setup(game: Dictionary) -> void:
	%League.text = game["league"]
	%HomeLogo.show_url(game["home"]["logo"])
	%AwayLogo.show_url(game["away"]["logo"])
	_fill_side(%HomeName, %HomeScore, game["home"])
	_fill_side(%AwayName, %AwayScore, game["away"])
	match game["state"]:
		"pre":
			%State.text = "%s, %s" % [TrText.short_day(game["time"]), TrText.clock(game["time"])]
		"in":
			%State.text = "Devam ediyordu"
		_:
			%State.text = "Bitti"


func _fill_side(title: Label, score: Label, side: Dictionary) -> void:
	title.text = side["name"]
	title.theme_type_variation = "TeamNameBold" if side["winner"] else "TeamName"
	score.text = side["score"]
