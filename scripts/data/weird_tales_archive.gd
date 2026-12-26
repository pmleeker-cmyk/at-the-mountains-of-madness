class_name WeirdTalesArchive
extends RefCounted
## Curated 1927-1931 Weird Tales & primary-source cross-reference archive
## exclusively for the classic Weird Tales Triumvirate:
##   - H. P. Lovecraft (Providence, RI)
##   - Clark Ashton Smith (Auburn, CA)
##   - Robert E. Howard (Cross Plains, TX)
##
## Each entry pairs real bibliographic metadata and public-domain reading links
## with an in-world Miskatonic cross-citation deduction and expedition boon.

const AUTHORS: Array[String] = ["lovecraft", "smith", "howard"]

const AUTHOR_LABELS := {
	"lovecraft": "H. P. Lovecraft (Providence, RI)",
	"smith": "Clark Ashton Smith (Auburn, CA)",
	"howard": "Robert E. Howard (Cross Plains, TX)",
}

const ENTRY_ORDER: Array[String] = [
	"lovecraft_cthulhu",
	"lovecraft_dunwich",
	"lovecraft_colour",
	"smith_satampra",
	"smith_saturn",
	"howard_black_stone",
	"howard_children_night",
]

const ENTRIES := {
	"lovecraft_cthulhu": {
		"id": "lovecraft_cthulhu",
		"author": "lovecraft",
		"author_name": "H. P. Lovecraft",
		"title": "The Call of Cthulhu",
		"publication": "Weird Tales · February 1928",
		"tome": "Cyclopean Bas-Relief & Polar Geometry",
		"url": "https://en.wikisource.org/wiki/The_Call_of_Cthulhu",
		"excerpt": "\"The geometry of the dream-place he saw was abnormal, non-Euclidean, and loathsomely redolent of spheres and dimensions apart from ours.\"",
		"margin_note": "Miskatonic Margin Note: The acute-angle masonry reported in the South Pacific matches Lake's aerial photographs of the Antarctic foothills almost degree for degree.",
		"boon_label": "+6 Starting Insight",
		"boon": {"insight": 6.0},
	},
	"lovecraft_dunwich": {
		"id": "lovecraft_dunwich",
		"author": "lovecraft",
		"author_name": "H. P. Lovecraft",
		"title": "The Dunwich Horror",
		"publication": "Weird Tales · April 1929",
		"tome": "Necronomicon & Powder of Ibn-Ghazi",
		"url": "https://en.wikisource.org/wiki/The_Dunwich_Horror",
		"excerpt": "\"Not a single book in the college library was more closely guarded than the Latin Necronomicon of Olaus Wormius.\"",
		"margin_note": "Miskatonic Margin Note: Dr. Armitage still keeps the Ibn-Ghazi dust formula locked behind the Librarian's lectern—useful against invisible atmospheric anomalies.",
		"boon_label": "+1 Thermite / Salt Flare",
		"boon": {"thermite_flares": 1, "insight": 4.0},
	},
	"lovecraft_colour": {
		"id": "lovecraft_colour",
		"author": "lovecraft",
		"author_name": "H. P. Lovecraft",
		"title": "The Colour Out of Space",
		"publication": "Amazing Stories · September 1927",
		"tome": "Arkham Aerolite Mineralogy",
		"url": "https://en.wikisource.org/wiki/The_Colour_Out_of_Space",
		"excerpt": "\"It was only by analogy that they called it colour at all... it shrank under the spectroscope and gave off a strange heat.\"",
		"margin_note": "Miskatonic Margin Note: Our Geology Dept. never explained the 1882 meteorite west of Arkham; insulated battery cells are essential if similar mineral cores lie in the polar ice.",
		"boon_label": "+15% Headlamp Battery",
		"boon": {"battery": 15.0, "insight": 4.0},
	},
	"smith_satampra": {
		"id": "smith_satampra",
		"author": "smith",
		"author_name": "Clark Ashton Smith",
		"title": "The Tale of Satampra Zeiros",
		"publication": "Weird Tales · November 1931 (ms. 1929)",
		"tome": "The Book of Eibon · Hyperborea",
		"url": "http://www.eldritchdark.com/writings/short-stories/210/the-tale-of-satampra-zeiros",
		"excerpt": "\"In elder Hyperborea, before the great glacier crept south over Commoriom, men whispered of the toad-like sleeper beneath Mount Voormithadreth.\"",
		"margin_note": "Miskatonic Margin Note: Smith's Hyperborean Book of Eibon parallels our pre-glacial Pnakotic fragments—packing an extra kerosene flask for sub-zero vaults is prudent.",
		"boon_label": "Hyperborean Frost-Ward (+1 Flask · +5 Insight)",
		"boon": {"flasks": 1, "insight": 5.0},
	},
	"smith_saturn": {
		"id": "smith_saturn",
		"author": "smith",
		"author_name": "Clark Ashton Smith",
		"title": "The Door to Saturn",
		"publication": "Weird Tales · January 1932 (ms. 1930)",
		"tome": "Eibon's Polar Threshold",
		"url": "http://www.eldritchdark.com/writings/short-stories/52/the-door-to-saturn",
		"excerpt": "\"Beyond the northern ice-rim lay thresholds that folded distance as parchment folds upon itself.\"",
		"margin_note": "Miskatonic Margin Note: Cross-referenced with Gilman's non-Euclidean notes—confirms that acute-angled stonework can bridge distant galleries.",
		"boon_label": "+6 Starting Insight",
		"boon": {"insight": 6.0},
	},
	"howard_black_stone": {
		"id": "howard_black_stone",
		"author": "howard",
		"author_name": "Robert E. Howard",
		"title": "The Black Stone",
		"publication": "Weird Tales · November 1931 (ms. 1930)",
		"tome": "Unausprechlichen Kulten (von Junzt)",
		"url": "https://en.wikisource.org/wiki/The_Black_Stone",
		"excerpt": "\"Friedrich von Junzt's Nameless Cults spoke of a black monolith set in a lost valley, older than the memory of mankind.\"",
		"margin_note": "Miskatonic Margin Note: Howard's citation of von Junzt's Unausprechlichen Kulten describes basal fracture seams identical to the Antarctic basalt bulkheads.",
		"boon_label": "Monolith Resonance (+1 Blasting Charge · +5 Insight)",
		"boon": {"charges": 1, "insight": 5.0},
	},
	"howard_children_night": {
		"id": "howard_children_night",
		"author": "howard",
		"author_name": "Robert E. Howard",
		"title": "The Children of the Night",
		"publication": "Weird Tales · April 1931",
		"tome": "Subterranean Cults & Nameless Cults",
		"url": "https://en.wikisource.org/wiki/The_Children_of_the_Night",
		"excerpt": "\"The prehistoric hammer was of a dark, unearthly stone, and its touch woke ancestral dread of subterranean things.\"",
		"margin_note": "Miskatonic Margin Note: Subterranean dwellers abhor sudden actinic light—packing spare magnesium flashbulbs is non-negotiable.",
		"boon_label": "+2 Magnesium Flashbulbs · +5 Insight",
		"boon": {"flashbulbs": 2, "insight": 5.0},
	},
}


static func format_bibliography(read_map: Dictionary, letters_received: Dictionary) -> String:
	var lines: Array[String] = ["WEIRD TALES BIBLIOGRAPHY · LOVECRAFT, SMITH & HOWARD"]
	var circle_keys := {
		"lovecraft": "circle_providence",
		"smith": "circle_auburn",
		"howard": "circle_cross_plains",
	}
	for auth in AUTHORS:
		lines.append("\n" + String(AUTHOR_LABELS[auth]))
		var any_for_auth := false
		for tid in ENTRY_ORDER:
			var e: Dictionary = ENTRIES[tid]
			if String(e["author"]) != auth:
				continue
			if bool(read_map.get(tid, false)):
				any_for_auth = true
				lines.append("  • \"%s\" (%s) — %s [%s]" % [String(e["title"]), String(e["publication"]), String(e["tome"]), String(e["url"])])
		var ck := String(circle_keys[auth])
		if bool(letters_received.get(ck, false)):
			any_for_auth = true
			lines.append("  • Epistolary Reply Filed: %s" % String(CampusCorrespondence.LETTERS[ck]["boon_label"]))
		if not any_for_auth:
			lines.append("  • (Browse the Faculty Lounge Weird Tales stack or post an inquiry from your Study Desk)")
	return "\n".join(lines)

