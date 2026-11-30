extends Node
## Flow-first navigation helper for the menu screens.
##
## The player should never wait for a menu screen to *exist*: the click is
## acknowledged on the spot, the screen is handed to the SceneTree from a
## pre-warmed cache, and any expensive content is built afterwards by the
## screen itself (see `codex.gd` and `about_roll.gd`).
##
## While a menu is idle, this autoload also decodes the icon set used by the
## codex, one texture per frame, so opening the codex does not pay a
## multi-hundred-millisecond image decode bill on the first frame.

const SCREEN_PATHS := [
	"res://scenes/codex.tscn",
	"res://scenes/about.tscn",
	"res://scenes/character_select.tscn",
	"res://scenes/main_menu.tscn",
	"res://scenes/prologue.tscn",
]

## One texture per cooldown keeps the idle menu from stuttering: a single
## decode is cheap, a burst of them is not.
const TEXTURE_PER_FRAME := 1
const TEXTURE_COOLDOWN := 0.06
const WEB_SCENE_COOLDOWN := 0.12

signal screen_warmed(path: String)
signal navigation_started(path: String)

var _scene_cache: Dictionary = {}
var _scene_pending: Dictionary = {}
var _texture_queue: Array[String] = []
var _texture_seen: Dictionary = {}
var _web_scene_queue: Array[String] = []
var _navigating := false
var _texture_cooldown := 0.0
var _web_scene_cooldown := 0.0
var warming_enabled := true


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_poll_scene_warmups()
	_texture_cooldown = maxf(0.0, _texture_cooldown - delta)
	if _texture_cooldown <= 0.0:
		_pump_texture_queue()
	_web_scene_cooldown = maxf(0.0, _web_scene_cooldown - delta)
	if _web_scene_cooldown <= 0.0:
		_pump_web_scene_queue()
	if _scene_pending.is_empty() and _texture_queue.is_empty() and _web_scene_queue.is_empty():
		set_process(false)


## Begins background loading of the given screens. Safe to call repeatedly.
func warm_screens(paths: Array = SCREEN_PATHS) -> void:
	if not warming_enabled:
		return
	for raw_path in paths:
		var path := str(raw_path)
		if path.is_empty() or _scene_cache.has(path) or _scene_pending.has(path):
			continue
		if not ResourceLoader.exists(path):
			continue
		var threaded := false
		if not OS.has_feature("web"):
			threaded = ResourceLoader.load_threaded_request(path, "PackedScene", true) == OK
		if threaded:
			_scene_pending[path] = true
			set_process(true)
			continue
		if OS.has_feature("web"):
			_web_scene_queue.append(path)
			continue
		var packed: PackedScene = ResourceLoader.load(
			path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE
		) as PackedScene
		if packed != null:
			_scene_cache[path] = packed
			screen_warmed.emit(path)
	if not _web_scene_queue.is_empty():
		set_process(true)


## Queues textures for one-per-frame decoding during idle time.
func warm_textures(paths: Array) -> void:
	if not warming_enabled:
		return
	for raw_path in paths:
		var path := str(raw_path)
		if path.is_empty() or _texture_seen.has(path) or not ResourceLoader.exists(path):
			continue
		_texture_seen[path] = true
		_texture_queue.append(path)
	if not _texture_queue.is_empty():
		set_process(true)


func is_screen_warmed(path: String) -> bool:
	return _scene_cache.has(path)


func cached_scene(path: String) -> PackedScene:
	return _scene_cache.get(path, null) as PackedScene


func warming_is_busy() -> bool:
	return not _scene_pending.is_empty() or not _texture_queue.is_empty()


## Swaps to `path` immediately. Returns false when another transition is
## already in flight, so callers can ignore duplicate clicks.
func goto(path: String) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	if _navigating:
		return false
	_navigating = true
	navigation_started.emit(path)
	var packed := cached_scene(path)
	if packed != null:
		tree.change_scene_to_packed(packed)
	else:
		tree.change_scene_to_file(path)
	call_deferred("_release_navigation")
	return true


## Native-only helper: the web build cannot load resources on a worker thread,
## so screens are loaded in place there while the click response is already on
## screen.
func _poll_scene_warmups() -> void:
	for raw_path in _scene_pending.keys():
		var path := str(raw_path)
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_scene_pending.erase(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			continue
		var packed := ResourceLoader.load_threaded_get(path) as PackedScene
		if packed != null:
			_scene_cache[path] = packed
			screen_warmed.emit(path)


func _pump_texture_queue() -> void:
	var budget := TEXTURE_PER_FRAME
	while budget > 0 and not _texture_queue.is_empty():
		var path := str(_texture_queue.pop_front())
		ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
		budget -= 1
	_texture_cooldown = TEXTURE_COOLDOWN


func _pump_web_scene_queue() -> void:
	if _web_scene_queue.is_empty():
		return
	var path := str(_web_scene_queue.pop_front())
	if not _scene_cache.has(path) and ResourceLoader.exists(path):
		var packed: PackedScene = ResourceLoader.load(
			path, "PackedScene", ResourceLoader.CACHE_MODE_REUSE
		) as PackedScene
		if packed != null:
			_scene_cache[path] = packed
			screen_warmed.emit(path)
	_web_scene_cooldown = WEB_SCENE_COOLDOWN


func _release_navigation() -> void:
	_navigating = false
