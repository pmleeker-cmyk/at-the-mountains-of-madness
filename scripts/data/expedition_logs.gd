class_name ExpeditionLogs
extends RefCounted
## Field notes found in supply crates, written by four members and friends of
## the expedition. Each run favours one author and mixes in the others.
##
## Many notes are hints about a tool, creature or place. A note with "needs" is
## only dealt once that feature is in the game: add the feature's name to
## FEATURES_IN_GAME in the same change that adds the feature.

const FEATURES_IN_GAME: Array[String] = ["mi_go", "flying_polyps"]

const DECK_ORDER: Array[String] = ["lake", "gedney", "pabodie", "armitage"]

const DECK_TITLES := {
	"lake": "LAKE'S DISSECTION LOG",
	"gedney": "GEDNEY'S MISSING NOTEBOOK",
	"pabodie": "PABODIE'S ENGINEERING LOG",
	"armitage": "ARMITAGE'S MISKATONIC CLIPPINGS",
}

# Insight gained for each note read from a deck (Armitage's clippings are scholarship)
const DECK_INSIGHT := {"armitage": 6.0}

const DECKS := {
	"lake": [
		{"text": "LAKE'S DISSECTION LOG (1/4): \"The dogs bolted at 3 a.m. Not a wolf sound—more like a five-note flute coming straight out of the basalt.\""},
		{"text": "LAKE'S DISSECTION LOG (2/4): \"Specimen 4 shows no circulatory failure—its tough crinoid tissues appear freshly thawed after forty million years.\""},
		{"text": "LAKE'S DISSECTION LOG (3/4): \"Gedney found footprints leading DOWN from the camp tarp. Broad, webbed, and still warm in the slush.\""},
		{"text": "LAKE'S DISSECTION LOG (4/4): \"If you read this, do NOT unseal the star-door. Flares blind the black protoplasm only for seconds.\""},
	],
	"gedney": [
		{"text": "GEDNEY'S MISSING NOTEBOOK (1/4): \"Followed the lead husky past the ice-ridge. Found tiny five-pointed soapstone stars buried in pre-Cambrian slate—just like Gilman's Arkham folklore notes.\""},
		{"needs": "flying_polyps", "text": "GEDNEY'S MISSING NOTEBOOK (2/4): \"Something half-seen whistled out of a floor grate and dragged me toward it across the frost. Fire didn't slow it—only dropping the stone bulkhead between us saved me.\""},
		{"needs": "mi_go", "text": "GEDNEY'S MISSING NOTEBOOK (3/4): \"Do not trust voices from the upper galleries! A winged pinkish-gray crustacean thing hung over the catwalk and called my name in Prof. Lake's voice before it dived. I kept low and it missed.\""},
		{"needs": "trapezohedron", "text": "GEDNEY'S MISSING NOTEBOOK (4/4): \"Locked myself near an asymmetric crinkly iron box. When my carbide lamp flickered out, three burning lobes opened in the ceiling dark. Keep a light burning there!\""},
	],
	"pabodie": [
		{"text": "PABODIE'S ENGINEERING LOG (1/4): \"Our lightweight boring drill struck hollow obsidian masonry below the Permian schist. Geothermal steam vents cycle every six seconds—hot enough to sear anything pursuing you.\""},
		{"needs": "uv_filter", "text": "PABODIE'S ENGINEERING LOG (2/4): \"Fitted a ultraviolet quartz filter from the Miskatonic Physics Wing onto a spare headlamp housing. It drains battery fast, but reveals refractive ice-glass and dimensional seams.\""},
		{"needs": "geophone", "text": "PABODIE'S ENGINEERING LOG (3/4): \"Left clockwork geophone thumper spikes in the supply tins. Planting one hammers the bedrock rhythmically—draws subterranean hunters away while mapping hollow walls.\""},
		{"needs": "aerolite", "text": "PABODIE'S ENGINEERING LOG (4/4): \"A fallen aerolite on the ridge radiates a colour outside the visible solar spectrum. Keep batteries clear of its core, or toss a flare through its vapor to supercharge the burn.\""},
	],
	"armitage": [
		{"needs": "trapezohedron", "text": "ARMITAGE'S MISKATONIC CLIPPINGS (1/4): \"[Confidential — Orne Library, Sept 1930] William: Alhazred's Necronomicon warns that the Antarctic Old Ones boxed a Shining Trapezohedron that summons a light-fearing Haunter in total darkness.\""},
		{"needs": "ibn_ghazi", "text": "ARMITAGE'S MISKATONIC CLIPPINGS (2/4): \"[Orne Library] Enclosed two tins of Ibn-Ghazi chemical salt flares from our 1928 Dunwich affair. Their blue-green dust clings to invisible wind-entities and quiets acoustic mimicry.\""},
		{"needs": "zann_pipe", "text": "ARMITAGE'S MISKATONIC CLIPPINGS (3/4): \"[Pnakotic Fragment] Before the Great Rebellion, the Old Ones pacified sentries and sealed void fissures using five-reed harmonic counter-tones—much like the Rue d'Auseil viol manuscripts.\""},
		{"text": "ARMITAGE'S MISKATONIC CLIPPINGS (4/4): \"[Arkham Postscript] If you survive the polar barrier, bring your exposed camera plates and mineral assays straight to Geology Hall. Something beneath Miskatonic's own vaults is answering your drill.\""},
	],
}


## The notes of one deck that can be dealt today.
static func available(deck: String) -> Array:
	var out: Array = []
	for entry in DECKS.get(deck, []):
		var needs := String(entry.get("needs", ""))
		if needs == "" or FEATURES_IN_GAME.has(needs):
			out.append(String(entry["text"]))
	return out


## Deals the notes for one run, in the order crates will hand them out: every
## available note of one favoured author, then one note from each other author.
## Returns {"favoured": deck, "notes": [{"deck": deck, "text": text}, ...]}.
static func deal(rng: RandomNumberGenerator) -> Dictionary:
	var decks: Array[String] = []
	for deck in DECK_ORDER:
		if not available(deck).is_empty():
			decks.append(deck)
	var favoured: String = decks[rng.randi_range(0, decks.size() - 1)]
	var notes: Array = []
	for text in available(favoured):
		notes.append({"deck": favoured, "text": text})
	for deck in decks:
		if deck != favoured:
			var pool := available(deck)
			notes.append({"deck": deck, "text": pool[rng.randi_range(0, pool.size() - 1)]})
	return {"favoured": favoured, "notes": notes}
