extends Node
## Haber görselleri. İndirir, küçültür, user://images/ altında saklar; internetsiz de açılır.
## Çözme ve küçültme arka planda yapılır, kaydırma takılmaz.

signal image_ready(url: String, texture: Texture2D)

const DIR := "user://images"
const MAX_PARALLEL := 5
const MAX_WIDTH := 1000
const MAX_BYTES := 8 * 1024 * 1024
const MEMORY_LIMIT := 80
const KEEP_DAYS := 5

## url -> Texture2D; en son kullanılan sonda durur.
var _memory: Dictionary = {}
var _queue: PackedStringArray = []
var _busy: Dictionary = {}
var _failed: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_delete_old_files()


## Hazırsa görseli verir. Değilse null döner, hazır olunca image_ready gelir.
func fetch(url: String) -> Texture2D:
	if _memory.has(url):
		var texture: Texture2D = _memory[url]
		_memory.erase(url)
		_memory[url] = texture
		return texture
	if not _busy.has(url) and not _queue.has(url) and not _failed.has(url):
		_queue.append(url)
		_start_next()
	return null


## Yeni sayı indirilince, daha önce alınamayan görseller yeniden denenir.
func retry_failed() -> void:
	_failed.clear()


func _start_next() -> void:
	while _busy.size() < MAX_PARALLEL and not _queue.is_empty():
		var url := _queue[0]
		_queue.remove_at(0)
		_busy[url] = true
		_load(url)


func _load(url: String) -> void:
	var path := DIR.path_join(url.md5_text() + ".webp")
	var image: Image = null
	if FileAccess.file_exists(path):
		image = await _in_background(func() -> Image: return _with_mipmaps(_decode(FileAccess.get_file_as_bytes(path))))
	else:
		var bytes := await _download(url)
		if not bytes.is_empty():
			image = await _in_background(func() -> Image: return _shrink_and_save(bytes, path))
	_busy.erase(url)
	if image:
		var texture := ImageTexture.create_from_image(image)
		_memory[url] = texture
		while _memory.size() > MEMORY_LIMIT:
			_memory.erase(_memory.keys()[0])
		image_ready.emit(url, texture)
	else:
		_failed[url] = true
	_start_next()


func _download(url: String) -> PackedByteArray:
	var request := HTTPRequest.new()
	request.timeout = 20.0
	request.body_size_limit = MAX_BYTES
	request.use_threads = true
	add_child(request)
	var result: Array = []
	if request.request(url) == OK:
		result = await request.request_completed
	request.queue_free()
	if result.is_empty() or result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return PackedByteArray()
	return result[3]


func _in_background(work: Callable) -> Image:
	var box: Array = []
	var task := WorkerThreadPool.add_task(func() -> void: box.append(work.call()))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return box[0]


static func _decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 12:
		return null
	var image := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = image.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		err = image.load_png_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		err = image.load_webp_from_buffer(bytes)
	return image if err == OK and not image.is_empty() else null


static func _shrink_and_save(bytes: PackedByteArray, path: String) -> Image:
	var image := _decode(bytes)
	if image == null:
		return null
	if image.get_width() > MAX_WIDTH:
		image.resize(MAX_WIDTH, maxi(1, image.get_height() * MAX_WIDTH / image.get_width()), Image.INTERPOLATE_LANCZOS)
	image.save_webp(path, true, 0.85)
	return _with_mipmaps(image)


static func _with_mipmaps(image: Image) -> Image:
	if image:
		image.generate_mipmaps()
	return image


func _delete_old_files() -> void:
	var limit := int(Time.get_unix_time_from_system()) - KEEP_DAYS * 86400
	for file_name in DirAccess.get_files_at(DIR):
		var path := DIR.path_join(file_name)
		if FileAccess.get_modified_time(path) < limit:
			DirAccess.remove_absolute(path)
