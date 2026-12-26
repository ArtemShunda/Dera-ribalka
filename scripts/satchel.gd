class_name Satchel
extends RefCounted
## What the player has with them ashore, apart from what is in their arms: the things in the bag, and the one in
## their hand. SatchelPage shows it, Explorer holds the thing in hand.

signal changed

## How much of the bag can be filled, as things never lie quite close together.
const FILLING := 0.5

var things: Array[SmallThing] = []
## Not in the bag meanwhile, or null.
var in_hand: SmallThing


func _init() -> void:
	things.append(SmallThing.new("Lantern"))


func has_room_for(thing: SmallThing) -> bool:
	var filled := _space(thing) + (_space(in_hand) if in_hand else 0.0)
	for other in things:
		filled += _space(other)
	return filled <= SatchelPage.space() * FILLING


func count(kind: String) -> int:
	return things.filter(func(thing: SmallThing) -> bool: return thing.kind == kind).size()


## New things fall in from above.
func add(thing: SmallThing) -> void:
	thing.is_settled = false
	things.append(thing)
	changed.emit()


func remove(thing: SmallThing) -> void:
	things.erase(thing)
	if in_hand == thing:
		in_hand = null
	changed.emit()


## Takes something from the bag into the hand. What was there goes back.
func take_out(thing: SmallThing) -> void:
	var before := in_hand
	things.erase(thing)
	in_hand = thing
	if before and before != thing:
		before.is_settled = false
		things.append(before)
	changed.emit()


func put_away() -> void:
	if in_hand:
		var thing := in_hand
		in_hand = null
		add(thing)


static func _space(thing: SmallThing) -> float:
	var size: Vector2 = thing.look().size
	return size.x * size.y
