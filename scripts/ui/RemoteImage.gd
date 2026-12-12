class_name RemoteImage
extends TextureRect
## İnternetten gelen görsel. Yuvarlak köşeli; yüklenene kadar düz renk gösterir.

const SHADER := preload("res://scripts/ui/rounded_image.gdshader")

@export var corner_radius := 12.0
## Altta yazı okunsun diye koyulaşma (0-1).
@export var shade := 0.0
@export var is_logo := false

var _url := ""

static var _blank: ImageTexture


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _blank == null:
		var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_blank = ImageTexture.create_from_image(image)


func _ready() -> void:
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if is_logo else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if not is_logo:
		var shader_material := ShaderMaterial.new()
		shader_material.shader = SHADER
		shader_material.set_shader_parameter("radius", corner_radius)
		shader_material.set_shader_parameter("shade", shade)
		material = shader_material
		resized.connect(_update_size)
		_update_size()
	ImageStore.image_ready.connect(_on_image_ready)
	ThemeManager.theme_changed.connect(_update_tint)


func show_url(url: String) -> void:
	_url = url if url.begins_with("https://") or url.begins_with("http://") else ""
	var ready_texture: Texture2D = null if _url.is_empty() else ImageStore.fetch(_url)
	texture = ready_texture if ready_texture else (null if is_logo else _blank)
	_update_tint()


func _on_image_ready(url: String, new_texture: Texture2D) -> void:
	if url != _url:
		return
	texture = new_texture
	_update_tint()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _update_tint() -> void:
	self_modulate = ThemeManager.palette["rule"] if texture == _blank else Color.WHITE


func _update_size() -> void:
	(material as ShaderMaterial).set_shader_parameter("size", size)
