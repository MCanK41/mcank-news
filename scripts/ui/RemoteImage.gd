class_name RemoteImage
extends Control
## İnternetten gelen görsel. Yuvarlak köşeli; yüklenene kadar düz renk gösterir.
## Gölgelendirici kullanmaz: özel canvas shader'ı bazı OpenGL ES cihazlarında hiç çizilmiyor.

const CORNER_STEPS := 10

@export var corner_radius := 12.0
## Altta yazı okunsun diye koyulaşma (0-1).
@export var shade := 0.0
@export var is_logo := false

var texture: Texture2D

var _url := ""

static var _shade_texture: GradientTexture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	ImageStore.image_ready.connect(_on_image_ready)
	ThemeManager.theme_changed.connect(queue_redraw)


func show_url(url: String) -> void:
	_url = url if url.begins_with("https://") or url.begins_with("http://") else ""
	texture = null if _url.is_empty() else ImageStore.fetch(_url)
	queue_redraw()


func _on_image_ready(url: String, new_texture: Texture2D) -> void:
	if url != _url:
		return
	texture = new_texture
	queue_redraw()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	if is_logo:
		if texture:
			var fitted := texture.get_size() * minf(size.x / texture.get_width(), size.y / texture.get_height())
			draw_texture_rect(texture, Rect2((size - fitted) * 0.5, fitted), false)
		return
	var outline := _rounded_outline()
	if texture:
		draw_colored_polygon(outline, Color.WHITE, _covering_uvs(outline), texture)
	else:
		draw_colored_polygon(outline, ThemeManager.palette["rule"])
	if shade > 0.0:
		var uvs := PackedVector2Array()
		for point in outline:
			uvs.append(point / size)
		draw_colored_polygon(outline, Color(1, 1, 1, shade), uvs, _get_shade_texture())


func _rounded_outline() -> PackedVector2Array:
	var radius := minf(corner_radius, minf(size.x, size.y) * 0.5)
	if radius <= 0.0:
		return PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var centers := [Vector2(radius, radius), Vector2(size.x - radius, radius),
		size - Vector2(radius, radius), Vector2(radius, size.y - radius)]
	var points := PackedVector2Array()
	for corner in 4:
		for step in CORNER_STEPS + 1:
			var angle := PI + PI * 0.5 * (corner + float(step) / CORNER_STEPS)
			points.append(centers[corner] + Vector2.from_angle(angle) * radius)
	return points


## Görsel alanı doldurur, taşan kenarları eşit kırpılır.
func _covering_uvs(points: PackedVector2Array) -> PackedVector2Array:
	var drawn := texture.get_size() * maxf(size.x / texture.get_width(), size.y / texture.get_height())
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append((point + (drawn - size) * 0.5) / drawn)
	return uvs


static func _get_shade_texture() -> GradientTexture2D:
	if _shade_texture == null:
		var gradient := Gradient.new()
		gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.62, 1.0])
		gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5), Color.BLACK])
		_shade_texture = GradientTexture2D.new()
		_shade_texture.gradient = gradient
		_shade_texture.width = 4
		_shade_texture.height = 256
		_shade_texture.fill_to = Vector2(0, 1)
	return _shade_texture
