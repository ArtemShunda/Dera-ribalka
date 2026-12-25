class_name PlayerLook
extends RefCounted
## What a player looks like: one choice per part. Kept between sessions, and small enough to
## send to other players later.

const PATH := "user://player.cfg"
const SECTION := "look"

const SKINS: Array[Color] = [Color(0.95, 0.76, 0.62), Color(0.85, 0.6, 0.45), Color(0.72, 0.49, 0.34),
		Color(0.57, 0.37, 0.25), Color(0.42, 0.27, 0.19), Color(0.3, 0.2, 0.16)]
const HAIR_COLORS: Array[Color] = [Color(0.14, 0.12, 0.13), Color(0.31, 0.2, 0.14), Color(0.5, 0.33, 0.21),
		Color(0.7, 0.32, 0.14), Color(0.86, 0.67, 0.35), Color(0.6, 0.59, 0.57), Color(0.91, 0.89, 0.84),
		Color(0.24, 0.47, 0.5), Color(0.66, 0.3, 0.42)]
const EYES: Array[Color] = [Color(0.4, 0.27, 0.17), Color(0.3, 0.5, 0.55), Color(0.36, 0.47, 0.3), Color(0.5, 0.42, 0.24),
		Color(0.45, 0.5, 0.54), Color(0.2, 0.15, 0.14)]
const FABRICS: Array[Color] = [Color(0.82, 0.58, 0.19), Color(0.82, 0.37, 0.17), Color(0.64, 0.2, 0.15),
		Color(0.56, 0.29, 0.4), Color(0.2, 0.28, 0.4), Color(0.18, 0.41, 0.45), Color(0.3, 0.43, 0.27),
		Color(0.43, 0.3, 0.2), Color(0.83, 0.77, 0.65), Color(0.5, 0.53, 0.54), Color(0.17, 0.18, 0.2)]

## Every choice: what the player reads, and the names or colours to choose from.
const PARTS := {
	"skin": ["Skin", SKINS],
	"eyes": ["Eyes", EYES],
	"hair": ["Hair", ["Bald", "Short", "Swept", "Curly", "Bob", "Long", "Bun", "Ponytail"]],
	"hair_color": ["Hair colour", HAIR_COLORS],
	"beard": ["Beard", ["None", "Moustache", "Goatee", "Full", "Long"]],
	"hat": ["Hat", ["None", "Rain hat", "Beanie", "Flat cap", "Captain", "Straw hat", "Headscarf"]],
	"hat_color": ["Hat colour", FABRICS],
	"top": ["Clothes", ["Raincoat", "Jumper", "Striped shirt", "Dungarees", "Waistcoat", "Dress"]],
	"top_color": ["Clothes colour", FABRICS],
	"trousers": ["Trousers", FABRICS],
	"boots": ["Boots", FABRICS],
}
## The fisherman the game was drawn with.
const USUAL := { "skin": 1, "eyes": 1, "hair": 1, "hair_color": 2, "beard": 3, "hat": 1, "hat_color": 0, "top": 0, "top_color": 0,
		"trousers": 4, "boots": 10 }

static var _mine: PlayerLook

var choices := USUAL.duplicate()
## What sets a villager apart and cannot be chosen: "girth", "jaw", "eye_size", "is_old",
## "is_child", "lashes", "apron". See Folk.
var traits := {}


## The look of the person at this computer.
static func mine() -> PlayerLook:
	if _mine == null:
		_mine = PlayerLook.new()
		var config := ConfigFile.new()
		config.load(PATH)  # Fails harmlessly before anything was chosen.
		for part: String in PARTS:
			_mine.choose(part, int(config.get_value(SECTION, part, USUAL[part])))
	return _mine


func choose(part: String, choice: int) -> void:
	choices[part] = clampi(choice, 0, options(part).size() - 1)


func save() -> void:
	var config := ConfigFile.new()
	for part: String in choices:
		config.set_value(SECTION, part, choices[part])
	config.save(PATH)


func shuffle() -> void:
	for part: String in PARTS:
		choices[part] = randi() % options(part).size()


func reset() -> void:
	choices = USUAL.duplicate()


func style(part: String) -> String:
	return PARTS[part][1][choices[part]]


func color(part: String) -> Color:
	return PARTS[part][1][choices[part]]


static func options(part: String) -> Array:
	return PARTS[part][1]
