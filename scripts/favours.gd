class_name Favours
## What people do for the player when they talk: food and herbs once a day, and a mended boat. There is no money yet,
## so nothing costs anything. Each favour comes with words of its own, said before the usual ones.

## Hours until somebody gives something again.
const REST := 20.0
## Who gives which small thing, and what they say.
const GIFTS := {
	"baker": ["Bread", ["You look like you skipped breakfast. Here, take a loaf.", "Yesterday's bread. Still better than today's fish.", "Take this one, it came out crooked. It tastes straight."]],
	"herb woman": ["Herbs", ["Take these. Chew them slowly when something hurts.", "Yarrow and willow. Bitter, but it closes a wound.", "You climb around too much. Keep a bundle with you."]],
}

## By the title of whoever gave something: when, in Climate.hours_passed.
static var _given := {}


## Before somebody begins to talk: gives them something to say, and what happens when the talk is over.
static func offer(who: Villager) -> void:
	who.favour = Callable()
	if not who.news.is_empty():
		return
	if who.title == "boat builder" and not who is Tenant:
		_offer_repair(who)
	elif GIFTS.has(who.title) and Climate.hours_passed - _given.get(who.title, -INF) >= REST:
		var gift: Array = GIFTS[who.title]
		var thing := SmallThing.new(gift[0])
		var satchel := Voyage.satchel
		if not satchel.has_room_for(thing) or satchel.count(gift[0]) >= 2:
			return
		who.news.assign([(gift[1] as Array).pick_random()])
		who.favour = func(hud: Hud) -> void:
			_given[who.title] = Climate.hours_passed
			satchel.add(thing)
			hud.tell("%s  –  %s in the satchel" % [GameInput.key_name(GameInput.SATCHEL), thing.title().capitalize()])


static func _offer_repair(who: Villager) -> void:
	var boat := who.get_tree().get_first_node_in_group("boat") as Boat
	if boat == null or Voyage.damage_of(boat.model).amount <= 0.0:
		return
	var damage := Voyage.damage_of(boat.model)
	var opening := "A few cracked planks. That's nothing." if damage.share() < 0.35 else "Did you sail her or throw her?" if damage.share() < 0.7 else "She floats? By what, good will?"
	who.news.assign([opening, "Leave her with me for a moment. Pitch, oakum, a few new boards... There. Dry as a church."])
	who.favour = func(hud: Hud) -> void:
		damage.repair()
		hud.tell("The boat is mended")
