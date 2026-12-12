extends Control
## Alt gezinme ve sayfa konteyneri. Sayfalar arası geçişi ve ekran ölçeğini yönetir.

enum Page { FRONT, SECTION, ARCHIVE, SETTINGS }

## Telefonda mantıksal genişlik yaklaşık 411 birim (1080 / 2.625).
const PHONE_WIDTH := 411.0
const WIDE_WIDTH := 720.0
const MAX_CONTENT_WIDTH := 600.0
const TOAST_SECONDS := 3.0

var _page := Page.FRONT
var _toast_tween: Tween

@onready var _pages: Array[Control] = [%FrontPage, %SectionPage, %Archive, %SettingsPage]
@onready var _nav: Array[Button] = [%NavFront, %NavSections, %NavArchive, %NavSettings]


func _ready() -> void:
	var group := ButtonGroup.new()
	for i in _nav.size():
		_nav[i].button_group = group
		_nav[i].pressed.connect(_on_nav_pressed.bind(i))
	%FrontPage.section_requested.connect(_open_section)
	%FrontPage.article_requested.connect(open_article)
	%SectionPage.article_requested.connect(open_article)
	%ArticlePage.closed.connect(close_article)
	%Archive.issue_opened.connect(_show_front_from_top)
	IssueStore.issue_loaded.connect(_on_issue_loaded)
	IssueStore.load_failed.connect(_show_toast)
	AppSettings.changed.connect(_refresh_page)
	get_window().size_changed.connect(_fit_screen)
	_fit_screen()
	show_page(Page.FRONT)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if %ArticlePage.visible:
				close_article()
			elif _page == Page.FRONT:
				get_tree().quit()
			else:
				show_page(Page.FRONT)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if is_node_ready():
				IssueStore.refresh_if_due()


func show_page(page: Page) -> void:
	_page = page
	for i in _pages.size():
		_pages[i].visible = i == page
	_nav[page].button_pressed = true
	_refresh_page()


func _refresh_page() -> void:
	_pages[_page].refresh()


func _on_nav_pressed(page: int) -> void:
	if page == Page.FRONT and _page == Page.FRONT:
		%FrontPage.scroll_to_top()
	elif page != _page:
		show_page(page as Page)


func _open_section(section_id: String, subsection_id := "") -> void:
	show_page(Page.SECTION)
	%SectionPage.show_section(section_id, subsection_id)


func open_article(section_id: String, subsection_id: String, article_id: String) -> void:
	for section: Dictionary in IssueStore.visible_sections():
		if section["id"] != section_id:
			continue
		for subsection: Dictionary in section["subsections"]:
			if subsection["id"] == subsection_id:
				%ArticlePage.visible = true
				%Layout.visible = false
				%ArticlePage.show_article(section, subsection, article_id)


func close_article() -> void:
	%ArticlePage.visible = false
	%Layout.visible = true


func _on_issue_loaded() -> void:
	if %ArticlePage.visible:
		close_article()
	_refresh_page()


func _show_front_from_top() -> void:
	show_page(Page.FRONT)
	%FrontPage.scroll_to_top()


func _show_toast(message: String) -> void:
	%ToastText.text = message
	%Toast.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_callback(func() -> void: %Toast.visible = false)


## Yazılar kısa telefonda da tablette de aynı fiziksel boyda kalsın; çentik ve sistem
## çubukları içeriği kapatmasın.
func _fit_screen() -> void:
	var window := get_window()
	var pixels := Vector2(window.size)
	if pixels.x < 1.0 or pixels.y < 1.0:
		return
	var base := Vector2(window.content_scale_size)
	var stretch := minf(pixels.x / base.x, pixels.y / base.y)
	var logical_width := PHONE_WIDTH if pixels.x / pixels.y < 0.65 else WIDE_WIDTH
	var scale_to := pixels.x / logical_width / stretch
	if not is_equal_approx(window.content_scale_factor, scale_to):
		window.content_scale_factor = scale_to
	var to_logical := logical_width / pixels.x
	var side := maxi(0, int((logical_width - MAX_CONTENT_WIDTH) / 2.0))
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		top = maxf(0.0, safe.position.y - window.position.y) * to_logical
		bottom = maxf(0.0, window.position.y + pixels.y - safe.end.y) * to_logical
	%Safe.add_theme_constant_override("margin_left", side)
	%Safe.add_theme_constant_override("margin_right", side)
	%Safe.add_theme_constant_override("margin_top", ceili(top))
	%Safe.add_theme_constant_override("margin_bottom", ceili(bottom))
