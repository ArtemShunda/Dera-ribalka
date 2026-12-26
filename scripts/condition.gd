class_name Condition
extends RefCounted
## How the player is: hurt or not, hungry or not. There are no bars: ConditionView shows it on the picture and
## in sounds, Explorer and Crew on the body. Voyage.condition is the player's.

signal was_hurt(amount: float)
## Hunger or wounds were too much. What happens then is up to ConditionView.
signal collapsed
signal has_eaten

enum Health { FINE, HURT, BADLY_HURT }
enum Hunger { FED, NORMAL, HUNGRY, STARVING }

const SECTION := "game"
## Hours of the game that a full stomach lasts.
const STOMACH := 48.0
## Below these shares of it one is hungry, and starving. Starving takes the health away until the stomach is empty.
const HUNGRY := 0.5
const STARVING := 0.25
## Below these shares of the health one is hurt, and badly hurt.
const HURT := 0.75
const BADLY_HURT := 0.4
## Hours in which one heals completely after a meal, and without hunger in the game.
const HEALING := 16.0
const HEALING_WITHOUT_HUNGER := 24.0
## Hours that one feels well after a meal.
const FED_HOURS := 8.0
## Nobody gets as hungry while they sleep.
const SLEEPING_APPETITE := 0.5
## Metres a second at which a fall begins to hurt (about 4 m), and how much more would be deadly.
const SOFT_LANDING := 10.5
const HARD_LANDING := 9.0
## Seconds that one can run when starving or badly hurt, hungry, or hurt.
const BREATH := Vector3(6.0, 14.0, 10.0)

## Chosen in the settings.
static var is_hunger_on := true
static var _is_loaded := false

## Both from 0 to 1.
var health := 1.0
var food := 1.0
## 1 is rested, 0 out of breath.
var breath := 1.0
var _is_winded := false
var _fed_hours := 0.0
var _lived_until := 0.0
var _is_down := false


func _init() -> void:
	load_choices()


static func load_choices() -> void:
	if _is_loaded:
		return
	_is_loaded = true
	var config := ConfigFile.new()
	config.load(GameInput.path)  # Fails harmlessly on first launch.
	is_hunger_on = bool(config.get_value(SECTION, "hunger", true))


static func save_choices() -> void:
	var config := ConfigFile.new()
	config.load(GameInput.path)  # Keep whatever other settings tabs have stored.
	config.set_value(SECTION, "hunger", is_hunger_on)
	if config.save(GameInput.path) != OK:
		push_warning("Could not save settings to %s" % GameInput.path)


func health_state() -> Health:
	return Health.BADLY_HURT if health < BADLY_HURT else Health.HURT if health < HURT else Health.FINE


func hunger_state() -> Hunger:
	if not is_hunger_on:
		return Hunger.NORMAL
	if food < STARVING:
		return Hunger.STARVING
	if food < HUNGRY:
		return Hunger.HUNGRY
	return Hunger.FED if _fed_hours > 0.0 else Hunger.NORMAL


## In plain words for the satchel, or "" when all is well.
func describe() -> String:
	var words := PackedStringArray()
	if health_state() != Health.FINE:
		words.append("Badly hurt" if health_state() == Health.BADLY_HURT else "Hurt")
	match hunger_state():
		Hunger.FED: words.append("Well fed")
		Hunger.HUNGRY: words.append("Hungry")
		Hunger.STARVING: words.append("Starving")
	return ",  ".join(words)


## Lets the time pass that went by since the last call.
func live() -> void:
	var hours := Climate.hours_passed - _lived_until
	_lived_until = Climate.hours_passed
	if hours <= 0.0 or _is_down:
		return
	_fed_hours = maxf(_fed_hours - hours, 0.0)
	if not is_hunger_on:
		health = minf(health + hours / HEALING_WITHOUT_HUNGER, 1.0)
		return
	# Only the hours after the hunger became too much count.
	var left := (food - STARVING) * STOMACH
	food = maxf(food - hours / STOMACH, 0.0)
	if hunger_state() == Hunger.FED:
		health = minf(health + hours / HEALING, 1.0)
	elif food < STARVING:
		_lose(minf(hours, hours - left) / (STARVING * STOMACH))


## A night in bed, which has passed already. It heals everything, but not on an empty stomach.
func sleep() -> void:
	var hours := Climate.hours_passed - _lived_until
	_lived_until = Climate.hours_passed
	_fed_hours = 0.0
	breath = 1.0
	if is_hunger_on:
		food = maxf(food - hours / STOMACH * SLEEPING_APPETITE, minf(food, 0.03))
	if hunger_state() != Hunger.STARVING:
		health = 1.0


## Whether it would do any good.
func can_use(meal: float, cure: float) -> bool:
	return meal > 0.0 and is_hunger_on and food < 0.95 or (cure > 0.0 or meal > 0.0) and health < 1.0


## "meal" fills the stomach by so much, "cure" heals so much at once, or harms below 0.
func eat(meal: float, cure := 0.0) -> void:
	food = minf(food + meal, 1.0)
	if cure >= 0.0:
		health = minf(health + cure, 1.0)
		if meal >= 0.2:
			_fed_hours = FED_HOURS
	else:
		# Bad food alone does not knock anybody down.
		health = maxf(health + cure, minf(health, 0.1))
	has_eaten.emit()


## Lands on the ground at so many metres a second.
func land(speed: float) -> void:
	hurt((speed - SOFT_LANDING) / HARD_LANDING)


func hurt(amount: float) -> void:
	if amount > 0.0 and not _is_down:
		was_hurt.emit(amount)
		_lose(amount)


func _lose(amount: float) -> void:
	health = maxf(health - amount, 0.0)
	if health <= 0.0 and not _is_down:
		_is_down = true
		collapsed.emit()


func is_down() -> bool:
	return _is_down


## Somebody looked after the player: weak and still hungry, but alive.
func recover() -> void:
	_is_down = false
	_lived_until = Climate.hours_passed
	_fed_hours = 0.0
	breath = 1.0
	_is_winded = false
	health = 0.6
	food = maxf(food, 0.45)


## For somebody who wakes up in their own bed after the boat went down.
func wake() -> void:
	_is_down = false
	sleep()


## How fast one gets along compared to usual.
func pace() -> float:
	var state := health_state()
	return 0.72 if state == Health.BADLY_HURT else 0.87 if state == Health.HURT else 1.07 if hunger_state() == Hunger.FED else 1.0


## Whether one can still run. Hungry or hurt people get out of breath.
func can_run() -> bool:
	return health_state() != Health.BADLY_HURT and not _is_winded


func run(delta: float, is_running: bool) -> void:
	var longest := 0.0
	if hunger_state() == Hunger.STARVING:
		longest = BREATH.x
	elif health_state() == Health.HURT:
		longest = BREATH.z
	elif hunger_state() == Hunger.HUNGRY:
		longest = BREATH.y
	if is_running and longest > 0.0:
		breath = maxf(breath - delta / longest, 0.0)
	else:
		breath = minf(breath + delta / 9.0, 1.0)
	_is_winded = breath <= 0.0 or _is_winded and breath < 0.45
