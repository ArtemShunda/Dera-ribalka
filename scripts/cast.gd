class_name Cast
## The people of the village: what each of them wears and what sets them apart.
## See PlayerLook for the choices, and Folk for the traits.

const PEOPLE := {
	"boat builder": [{ "skin": 2, "eyes": 2, "hair": 3, "hair_color": 3, "beard": 1, "hat": 3, "hat_color": 7, "top": 3, "top_color": 5, "trousers": 7, "boots": 7 },
			{ "girth": 1.1, "jaw": 1.08 }],
	"old miner": [{ "skin": 1, "eyes": 4, "hair": 1, "hair_color": 5, "beard": 3, "hat": 3, "hat_color": 10, "top": 4, "top_color": 7, "trousers": 10, "boots": 7 },
			{ "is_old": true, "girth": 0.98, "stoop": 0.1 }],
	"widow": [{ "skin": 0, "eyes": 4, "hair": 6, "hair_color": 5, "beard": 0, "hat": 6, "hat_color": 10, "top": 5, "top_color": 10, "trousers": 10, "boots": 10 },
			{ "is_old": true, "lashes": true, "girth": 0.96, "jaw": 0.9, "eye_size": 0.94, "stoop": 0.06 }],
	"washerwoman": [{ "skin": 2, "eyes": 0, "hair": 6, "hair_color": 1, "beard": 0, "hat": 0, "top": 5, "top_color": 6, "trousers": 6, "boots": 7 },
			{ "lashes": true, "apron": true, "girth": 1.13, "eye_size": 0.98 }],
	"deckhand": [{ "skin": 3, "eyes": 0, "hair": 3, "hair_color": 0, "beard": 2, "hat": 2, "hat_color": 4, "top": 1, "top_color": 9, "trousers": 4, "boots": 10 },
			{ "jaw": 1.1 }],
	"pedlar": [{ "skin": 1, "eyes": 3, "hair": 2, "hair_color": 1, "beard": 1, "hat": 3, "hat_color": 6, "top": 4, "top_color": 2, "trousers": 7, "boots": 7 },
			{ "girth": 1.22, "jaw": 1.12 }],
	"angler": [{ "skin": 1, "eyes": 1, "hair": 5, "hair_color": 4, "beard": 0, "hat": 5, "hat_color": 5, "top": 2, "top_color": 5, "trousers": 7, "boots": 6 },
			{ "lashes": true, "girth": 0.94, "jaw": 0.88, "eye_size": 0.97 }],
	"girl": [{ "skin": 2, "eyes": 2, "hair": 7, "hair_color": 3, "beard": 0, "hat": 0, "top": 3, "top_color": 4, "trousers": 4, "boots": 7 },
			{ "is_child": true, "lashes": true, "jaw": 1.08, "eye_size": 0.98 }],
	"boy": [{ "skin": 1, "eyes": 0, "hair": 3, "hair_color": 4, "beard": 0, "hat": 2, "hat_color": 2, "top": 1, "top_color": 5, "trousers": 7, "boots": 10 },
			{ "is_child": true, "jaw": 1.12, "eye_size": 0.96 }],
	"night watchman": [{ "skin": 1, "eyes": 4, "hair": 0, "hair_color": 5, "beard": 4, "hat": 1, "hat_color": 10, "top": 0, "top_color": 4, "trousers": 10, "boots": 10 },
			{ "is_old": true, "girth": 1.04 }],
	"baker": [{ "skin": 0, "eyes": 1, "hair": 6, "hair_color": 2, "beard": 0, "hat": 6, "hat_color": 0, "top": 5, "top_color": 9, "trousers": 9, "boots": 7 },
			{ "lashes": true, "apron": true, "girth": 1.18, "jaw": 1.06, "eye_size": 0.96 }],
	"net mender": [{ "skin": 2, "eyes": 0, "hair": 1, "hair_color": 1, "beard": 3, "hat": 2, "hat_color": 1, "top": 1, "top_color": 6, "trousers": 10, "boots": 7 },
			{ "girth": 1.14, "jaw": 1.12 }],
	"herb woman": [{ "skin": 3, "eyes": 2, "hair": 5, "hair_color": 0, "beard": 0, "hat": 0, "top": 5, "top_color": 3, "trousers": 7, "boots": 7 },
			{ "lashes": true, "girth": 0.95, "jaw": 0.92, "eye_size": 0.96 }],
	"bell ringer": [{ "skin": 0, "eyes": 4, "hair": 0, "hair_color": 6, "beard": 1, "hat": 0, "top": 4, "top_color": 4, "trousers": 7, "boots": 10 },
			{ "is_old": true, "girth": 0.94, "jaw": 0.96, "stoop": 0.08 }],
}


static func look(who: String) -> PlayerLook:
	var made := PlayerLook.new()
	for part: String in PEOPLE[who][0]:
		made.choose(part, PEOPLE[who][0][part])
	made.traits = PEOPLE[who][1]
	return made


## Where the painting for the dialogue window is, or nothing if there is none.
static func portrait_path(who: String) -> String:
	var path := "res://assets/portraits/%s.webp" % who.replace(" ", "_")
	return path if ResourceLoader.exists(path) else ""
