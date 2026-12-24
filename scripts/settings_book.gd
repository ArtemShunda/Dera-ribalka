extends Control
## Settings as an open journal. Every child of Pages becomes a page with its own cloth bookmark,
## named after the node, so a new settings tab only needs a new child there.

const BOOKMARK := preload("res://assets/ui/bookmark.png")
## Cloth colours, handed out to the bookmarks in order.
const COLORS: Array[Color] = [
	Color(0.80, 0.55, 0.22), Color(0.25, 0.47, 0.47), Color(0.42, 0.50, 0.27), Color(0.47, 0.36, 0.52),
]
const BOOKMARK_HEIGHT := 48.0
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
		_add_bookmark(page)
	open_page(_pages.get_child(0))


func open_page(page: Control) -> void:
	_heading.text = page.name
	for other: Control in _bookmarks:
		other.visible = other == page
		_slide(_bookmarks[other], LENGTH_OPEN if other == page else LENGTH_IDLE)


func _add_bookmark(page: Control) -> void:
	var color := COLORS[_bookmarks.size() % COLORS.size()]
	var bookmark := Button.new()
	bookmark.text = page.name
	bookmark.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bookmark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bookmark.custom_minimum_size = Vector2(LENGTH_IDLE, BOOKMARK_HEIGHT)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		bookmark.add_theme_color_override(color_name, Color(1.0, 0.96, 0.86))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		bookmark.add_theme_stylebox_override(state, _cloth(color, state))
	bookmark.pressed.connect(open_page.bind(page))
	bookmark.mouse_entered.connect(func() -> void:
		if not page.visible:
			_slide(bookmark, LENGTH_HOVER))
	bookmark.mouse_exited.connect(func() -> void:
		if not page.visible:
			_slide(bookmark, LENGTH_IDLE))
	_bookmark_column.add_child(bookmark)
	_bookmarks[page] = bookmark


func _cloth(color: Color, state: String) -> StyleBox:
	if state == "focus":
		return StyleBoxEmpty.new()
	var cloth := StyleBoxTexture.new()
	cloth.texture = BOOKMARK
	cloth.modulate_color = color.lightened(0.12) if state == "hover" else color
	# Stretch only the plain middle, never the notched end.
	cloth.texture_margin_left = 24.0
	cloth.texture_margin_right = 48.0
	cloth.content_margin_left = 18.0
	cloth.content_margin_right = 30.0
	cloth.content_margin_top = 4.0
	cloth.content_margin_bottom = 7.0
	return cloth


func _slide(bookmark: Control, length: float) -> void:
	if not is_visible_in_tree():
		bookmark.custom_minimum_size.x = length
		return
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(bookmark, "custom_minimum_size:x", length, 0.15)
