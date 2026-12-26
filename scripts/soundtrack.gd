class_name Soundtrack
extends AudioStreamPlayer
## The music of the game: a random piece now and then, with long quiet spells in between, in which only the
## sea and the wind are heard. It goes on through doors and from one level to the next.

const FOLDER := "res://assets/audio/music/"
## How long it stays quiet between two pieces, in seconds: at least, and at most.
const QUIET := Vector2(150.0, 420.0)
## The same before the first piece.
const FIRST_QUIET := Vector2(8.0, 30.0)
const VOLUME_DB := -5.7
const FADE_IN := 2.5
const FADE_OUT := 8.0
## How long a sample lasts while the player moves the volume slider in a quiet spell, in seconds.
const SAMPLE := 4.0
## Name -> file. All of them are equally loud, except the first, see _begin().
const PIECES := {
	"Calm Sea": "res://assets/audio/music_calm_sea.ogg",
	"Nostalgic Piano": FOLDER + "nostalgic_piano.ogg",
	"Isolation Waltz": FOLDER + "isolation_waltz.ogg",
	"Night Vigil": FOLDER + "night_vigil.ogg",
	"Burt's Requiem": FOLDER + "burts_requiem.ogg",
	"Winter": FOLDER + "winter.ogg",
	"Ice and Snow": FOLDER + "ice_and_snow.ogg",
	"Bleu": FOLDER + "bleu.ogg",
	"Someday": FOLDER + "someday.ogg",
	"Reflecting on Ideals": FOLDER + "reflecting_on_ideals.ogg",
}
## Never heard by chance while playing, only when something asks for them with choose().
const ONLY_ON_REQUEST: Array[String] = ["Bleu"]
## This one is short and has no end of its own, so it is heard twice and fades out.
const LOOPED := "Calm Sea"

static var _only: Soundtrack

## What is heard, or "" in a quiet spell.
var piece := ""
## Seconds until the next piece.
var quiet_left := 0.0
var _next := ""
## Pieces that have not had their turn yet.
var _bag: Array[String] = []
var _last := ""
## Seconds until this piece fades out, or INF if it ends by itself.
var _left := INF
var _is_sample := false
var _fade: Tween


## Starts the music, unless it is playing already. Every level calls this.
static func start(tree: SceneTree) -> void:
	if is_instance_valid(_only):
		return
	_only = Soundtrack.new()
	_only.name = "Soundtrack"
	# Beside the levels, so that it outlives them.
	tree.root.add_child.call_deferred(_only)


## The one that plays, or null.
static func current() -> Soundtrack:
	return _only if is_instance_valid(_only) else null


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	SoundGroups.assign(self, SoundGroups.MUSIC)
	finished.connect(_fall_quiet)
	quiet_left = randf_range(FIRST_QUIET.x, FIRST_QUIET.y)


func _process(delta: float) -> void:
	if piece:
		_left -= delta
		if _left <= 0.0:
			_left = INF
			_fade_to(0.0, 1.0 if _is_sample else FADE_OUT)
			_fade.tween_callback(_fall_quiet)
		return
	# Time spent in the menu or on the map does not count.
	if not get_tree().paused:
		quiet_left -= delta
	if _next == "":
		_next = _draw()
		ResourceLoader.load_threaded_request(PIECES[_next])
	elif quiet_left <= 0.0 and ResourceLoader.load_threaded_get_status(PIECES[_next]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_begin()


## Plays this piece now, or falls quiet if it is "".
func choose(title: String) -> void:
	_drop_next()
	if title == "":
		_fall_quiet()
		return
	_next = title
	_bag.erase(title)
	ResourceLoader.load_threaded_request(PIECES[title])
	_begin()


## Lets the player hear how loud the music is, also in a quiet spell.
func sample() -> void:
	if piece and not _is_sample:
		return
	if piece == "":
		if _next == "":
			_next = _draw()
			ResourceLoader.load_threaded_request(PIECES[_next])
		var kept := quiet_left
		_begin()
		quiet_left = kept
		# Not from the start: many begin very softly.
		seek(stream.get_length() * 0.4)
		_fade_to(1.0, 0.3)
		_is_sample = true
	elif _left == INF:
		# It was fading out already.
		_fade_to(1.0, 0.3)
	_left = SAMPLE


func _begin() -> void:
	var recording := ResourceLoader.load_threaded_get(PIECES[_next]) as AudioStreamOggVorbis
	piece = _next
	_last = _next
	_next = ""
	_is_sample = false
	recording.loop = piece == LOOPED
	stream = recording
	volume_linear = 0.0
	play()
	_left = recording.get_length() * 2.0 - FADE_OUT if recording.loop else INF
	_fade_to(1.0, FADE_IN)


func _fall_quiet() -> void:
	if _fade:
		_fade.kill()
	stop()
	stream = null
	if not _is_sample:
		quiet_left = randf_range(QUIET.x, QUIET.y)
	_is_sample = false
	piece = ""


## Every piece has its turn before one comes back, and never the same one twice in a row.
func _draw() -> String:
	if _bag.is_empty():
		_bag.assign(PIECES.keys().filter(func(title: String) -> bool: return title not in ONLY_ON_REQUEST))
		_bag.shuffle()
		if _bag[-1] == _last:
			_bag.reverse()
	return _bag.pop_back()


func _drop_next() -> void:
	if _next:
		# Fetched for nothing, but it has to be collected.
		ResourceLoader.load_threaded_get(PIECES[_next])
		_bag.push_front(_next)
		_next = ""


func _fade_to(part: float, time: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	# "Calm Sea" was recorded louder than the others.
	var full := db_to_linear(VOLUME_DB - (3.3 if piece == LOOPED else 0.0))
	_fade.tween_property(self, "volume_linear", full * part, time)


func _exit_tree() -> void:
	_drop_next()
