extends Control
## Settings as an open journal. Every child of Pages becomes a page with its own cloth bookmark,
## named after the node, so a new settings tab only needs a new child there.

const RIBBON := preload("res://assets/ui/bookmark.svg")
const RIBBON_SIZE := Vector2(150.0, 50.0)
## Cloth colours, handed out to the bookmarks in order.
const COLORS: Array[Color] = [
	Color(0.76, 0.48, 0.16), Color(0.16, 0.42, 0.45), Color(0.38, 0.45, 0.20), Color(0.38, 0.27, 0.45),
]
## How far a bookmark sticks out: normally, under the mouse, and for the open page.
const LENGTH_IDLE := 116.0
const LENGTH_HOVER := 128.0
const LENGTH_OPEN := 146.0

var _bookmarks := {}

@onready var _pages: Control = $Pages
@onready var _heading: Label = $Heading
@onready var _bookmark_column: VBoxContainer = $Bookmarks


func _ready() -> void:
	for page: Control in _pages.get_children():
		if page.get("ONLY_FOR_TESTING") and not OS.is_debug_build():
			page.hide()
			continue
		_add_bookmark(page)
	open_page(_pages.get_child(0))


func open_page(page: Control) -> void:
	_heading.text = page.name
	for other: Control in _bookmarks:
		other.visible = other == page
		_slide(_bookmarks[other], LENGTH_OPEN if other == page else LENGTH_IDLE)


func _add_bookmark(page: Control) -> void:
	var color := COLORS[_bookmarks.size() % COLORS.size()]
	# The ribbon hangs from the right end of the button, and the button clips the rest of it,
	# so changing the button's width makes the ribbon slide out from under the page.
	var bookmark := Button.new()
	bookmark.text = page.name
	bookmark.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bookmark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bookmark.custom_minimum_size = Vector2(LENGTH_IDLE, RIBBON_SIZE.y)
	bookmark.clip_contents = true
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = 18.0
	margins.content_margin_bottom = 5.0
	for state: String in ["normal", "hover", "pressed", "focus"]:
		bookmark.add_theme_stylebox_override(state, margins)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		bookmark.add_theme_color_override(color_name, Color.WHITE)

	var ribbon := TextureRect.new()
	ribbon.texture = RIBBON
	ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.show_behind_parent = true
	ribbon.self_modulate = color
	ribbon.anchor_left = 1.0
	ribbon.anchor_right = 1.0
	ribbon.offset_left = -RIBBON_SIZE.x
	ribbon.offset_bottom = RIBBON_SIZE.y
	bookmark.add_child(ribbon)

	bookmark.pressed.connect(open_page.bind(page))
	bookmark.mouse_entered.connect(func() -> void:
		ribbon.self_modulate = color.lightened(0.15)
		if not page.visible:
			_slide(bookmark, LENGTH_HOVER))
	bookmark.mouse_exited.connect(func() -> void:
		ribbon.self_modulate = color
		if not page.visible:
			_slide(bookmark, LENGTH_IDLE))
	_bookmark_column.add_child(bookmark)
	_bookmarks[page] = bookmark


func _slide(bookmark: Control, length: float) -> void:
	if not is_visible_in_tree():
		bookmark.custom_minimum_size.x = length
		return
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(bookmark, "custom_minimum_size:x", length, 0.15)
