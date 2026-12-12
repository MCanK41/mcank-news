extends PanelContainer
## Haber kartlarının ortak davranışı: HeroCard, BigStory, StoryRow ve StoryTile bunu kullanır.
## Aralarındaki fark yalnızca sahnenin düzenidir.

signal tapped

## Başlığın tema stili; okununca "<stil>Read" olur.
@export var title_style := ""
## Yazılar görselin üstünde: hep beyaz kalır, okununca soluklaşmaz.
@export var text_on_image := false

var article_id := ""


func _ready() -> void:
	%Tap.tapped.connect(tapped.emit)
	ReadState.changed.connect(func() -> void: set_read(ReadState.is_read(IssueStore.current["id"], article_id)))


## section_title verilirse üst etikette bölüm adı da görünür (ana sayfa).
func setup(article: Dictionary, section_id: String, is_read: bool, section_title := "") -> void:
	article_id = article["id"]
	var focus: String = article["focus"]
	%Kicker.text = focus if not focus.is_empty() else section_title
	%Kicker.visible = not %Kicker.text.is_empty()
	%Kicker.theme_type_variation = &"HeroKicker" if text_on_image else ThemeManager.section_variation("Kicker", section_id)
	%Title.text = article["title"]
	%Meta.text = "%s · %s · %d dk" % [article["source"]["name"], TrText.clock(article["publishedAt"]), article["readMinutes"]]
	if has_node("%Short"):
		%Short.text = article["short"]
	%Image.show_url(article["image"])
	%Image.visible = not article["image"].is_empty() or text_on_image
	set_read(is_read)


func set_read(is_read: bool) -> void:
	if not text_on_image:
		%Title.theme_type_variation = title_style + ("Read" if is_read else "")
