extends RefCounted
class_name CampusCorrespondence
## 1931 Miskatonic University correspondence catalog, Field Kit Specializations,
## and calm Study shortwave broadcasts for Chapter 0.

const PERIOD_NAMES: Array[String] = ["MORNING", "AFTERNOON", "EVENING"]
const START_OCT_DAY: int = 12 # Monday, October 12, 1931

const LETTER_ORDER: Array[String] = [
	"armitage_reagent",
	"wilmarth_cylinder",
	"pabodie_schematics",
	"essex_innsmouth",
	"uscg_devils_reef",
	"dunwich_parish",
	"circle_providence",
	"circle_auburn",
	"circle_cross_plains",
]

const LETTERS: Dictionary = {
	"armitage_reagent": {
		"id": "armitage_reagent",
		"recipient": "Dr. Henry Armitage · Orne Memorial Library",
		"short": "Dr. Armitage (Ibn-Ghazi Reagent)",
		"transit_days": 1,
		"request_blurb": "Request photostat plates of the Pnakotic Fragments and a sealed phial of Ibn-Ghazi salt reagent from the curator's safe.",
		"reply_title": "REPLY · DR. HENRY ARMITAGE",
		"reply_tag": "Orne Library Courier",
		"reply_body": "\"My dear colleague — I am sending the photostat plates by library runner together with one sealed phial of Ibn-Ghazi reagent. Dust the air whenever you suspect an unseen presence; fire alone will not always suffice. Return the plates intact if you can. — H.A.\"\n\n[CORRESPONDENCE BOON: +1 Thermite/Salt Flare & +8 Insight on departure]",
		"boon_label": "+1 Salt Flare · +8 Insight",
		"journal_summary": "Dr. Armitage sent Pnakotic photostats and a phial of Ibn-Ghazi reagent by campus courier.",
	},
	"wilmarth_cylinder": {
		"id": "wilmarth_cylinder",
		"recipient": "Prof. Albert N. Wilmarth · Brattleboro, VT",
		"short": "Prof. Wilmarth (Wax Cylinder Notes)",
		"transit_days": 1,
		"request_blurb": "Ask Prof. Wilmarth for his phonetic transcript of the buzzing Vermont wax-cylinder voices to compare against Ross Island static.",
		"reply_title": "REPLY · PROF. ALBERT N. WILMARTH",
		"reply_tag": "Brattleboro Post",
		"reply_body": "\"Dyer — enclosed is my phonetic sheet of Akeley's phonograph cylinder. When that buzzing mimicry drops a half-tone, the winged scouts are about to stoop. Duck low or ignite a flare before they snip your dry-cell. Keep the lamp steady. — A.N.W.\"\n\n[CORRESPONDENCE BOON: Upper caches marked & +6 Insight on departure]",
		"boon_label": "Mi-Go Mimicry Notes · +6 Insight",
		"journal_summary": "Prof. Wilmarth mailed his phonetic analysis of the buzzing Vermont recordings, detailing how to read Mi-Go scout dives.",
	},
	"pabodie_schematics": {
		"id": "pabodie_schematics",
		"recipient": "Prof. Frank H. Pabodie · Miskatonic Engineering",
		"short": "Prof. Pabodie (Drill & Bulkhead Specs)",
		"transit_days": 1,
		"request_blurb": "Request Prof. Pabodie's structural fracture tables for pre-Cambrian slate and a requisition voucher for extra blasting powder.",
		"reply_title": "REPLY · PROF. FRANK H. PABODIE",
		"reply_tag": "Engineering Dept. Messenger",
		"reply_body": "\"Here are the fracture tables and a signed powder chit for Pier 4. Set your charges against the faulted basalt seams—never waste dynamite on solid five-pointed masonry. I have also packed an extra dry-cell lead. — F.H.P.\"\n\n[CORRESPONDENCE BOON: +1 Blasting Charge & +10% Headlamp Battery on departure]",
		"boon_label": "+1 Charge · +10% Battery",
		"journal_summary": "Prof. Pabodie delivered slate fracture schematics and a signed voucher for an additional blasting charge.",
	},
	"essex_innsmouth": {
		"id": "essex_innsmouth",
		"recipient": "Essex County Registry · Newburyport, MA",
		"short": "Essex Registry (1846 Innsmouth Survey)",
		"transit_days": 2,
		"request_blurb": "Request certified copies of the missing 1846 Innsmouth Harbor Survey and the 1927 Marsh Refining Co. gold-alloy assay.",
		"reply_title": "REPLY · ESSEX COUNTY REGISTRY",
		"reply_tag": "Newburyport Mail",
		"reply_body": "\"Enclosed is the only surviving abstract of the 1846 harbor soundings off Devil's Reef, together with a private metallurgist's note on the greenish Marsh gold alloy. A pencilled margin warns: 'Avoid the Gilman House after dark; check the transom bolts.'\"\n\n[INNSMOUTH DOSSIER LOGGED · +8 Insight on departure]",
		"boon_label": "Innsmouth Lead · +8 Insight",
		"journal_summary": "Newburyport Registry sent abstracts of the 1846 Innsmouth soundings and Marsh Refining alloy assay—unlocking the Innsmouth coastal lead.",
	},
	"uscg_devils_reef": {
		"id": "uscg_devils_reef",
		"recipient": "U.S. Coast Guard Station · Newburyport",
		"short": "USCG Station (Devil's Reef Sonar Log)",
		"transit_days": 2,
		"request_blurb": "Request the hydrophone bearing log recorded off Devil's Reef and the North Atlantic barometric storm chart.",
		"reply_title": "REPLY · U.S. COAST GUARD DISPATCH",
		"reply_tag": "Official Coastal Mail",
		"reply_body": "\"Per Miskatonic University request: Cutter Vigilant logged anomalous sub-surface bearings on 95.4 kHz at 0215 EST. Barometric gradient indicates severe polar-front troughs this season. Enclosed is our crystal tuning offset for REC-4 receivers.\"\n\n[CORRESPONDENCE BOON: Extended Sonar Relay & +1 Kerosene Flask on departure]",
		"boon_label": "USCG Sonar Offset · +1 Flask",
		"journal_summary": "USCG Newburyport shared Cutter Vigilant's 95.4 kHz hydrophone offset and autumn storm barometer tables.",
	},
	"dunwich_parish": {
		"id": "dunwich_parish",
		"recipient": "Miskatonic Valley Archive · Dunwich Parish",
		"short": "Dunwich Archive (Whateley & Sentinel Hill)",
		"transit_days": 2,
		"request_blurb": "Request parish land deeds for Sentinel Hill and any 1928 county sheriff reports mentioning the Whateley farmstead.",
		"reply_title": "REPLY · MISKATONIC VALLEY ARCHIVE",
		"reply_tag": "Upper Valley Post",
		"reply_body": "\"The old Sentinel Hill survey shows stone alignments predating 1692. County deputies noted flattened orchard rows in Cold Spring Glen and an unusual gathering of whippoorwills before the September storm of '28. We have included two magnesium flash plates from the archive.\"\n\n[DUNWICH DOSSIER LOGGED · +2 Flashbulbs & +6 Insight on departure]",
		"boon_label": "Dunwich Lead · +2 Flashbulbs",
		"journal_summary": "Upper Miskatonic Valley Archive sent Sentinel Hill stone surveys and 1928 Whateley sheriff records—unlocking the Dunwich lead.",
	},
	"circle_providence": {
		"id": "circle_providence",
		"recipient": "Antiquarian Correspondent · Providence, RI (H. P. Lovecraft)",
		"short": "Providence Letter (H. P. Lovecraft)",
		"transit_days": 1,
		"request_blurb": "Write to the Providence antiquarian circle regarding non-Euclidean cyclopean masonry and Olaus Wormius cross-citations.",
		"reply_title": "REPLY · PROVIDENCE, RHODE ISLAND",
		"reply_tag": "Weird Tales Epistolary Circle",
		"reply_body": "\"Dear Professor — Your inquiry concerning acute-angled polar stonework chimes eerily with certain antiquarian notes I have been gathering here in Providence. Keep your eye on the five-fold bas-reliefs; they are not decoration, but history.\"\n\n[CORRESPONDENCE BOON: +8 Insight on departure]",
		"boon_label": "+8 Insight · Cyclopean Notes",
		"journal_summary": "A Providence correspondent sent annotated antiquarian notes comparing polar five-pointed reliefs to coastal myth.",
	},
	"circle_auburn": {
		"id": "circle_auburn",
		"recipient": "Hyperborean Translator · Auburn, CA (Clark Ashton Smith)",
		"short": "Auburn Letter (Clark Ashton Smith)",
		"transit_days": 2,
		"request_blurb": "Inquire with the Auburn, California translator about Hyperborean glacial lore and the Book of Eibon.",
		"reply_title": "REPLY · AUBURN, CALIFORNIA",
		"reply_tag": "Weird Tales Epistolary Circle",
		"reply_body": "\"From the Sierra foothills, greetings — I enclose my marginal translation from the Book of Eibon concerning the great ice that crept over Commoriom. Carry this Hyperborean Frost-Ward charm and an extra kerosene flask when you enter the sub-zero vaults.\"\n\n[RELIC UNLOCKED: Book of Eibon Frost-Ward (-25% cold drain) · +1 Flask]",
		"boon_label": "Book of Eibon Frost-Ward (-25% cold) · +1 Flask",
		"journal_summary": "Clark Ashton Smith's Auburn correspondence unlocked the Book of Eibon Hyperborean Frost-Ward (-25% cold heat drain).",
	},
	"circle_cross_plains": {
		"id": "circle_cross_plains",
		"recipient": "Frontier Folklorist · Cross Plains, TX (Robert E. Howard)",
		"short": "Cross Plains Letter (Robert E. Howard)",
		"transit_days": 2,
		"request_blurb": "Write to the Cross Plains, Texas folklorist about Friedrich von Junzt's Unausprechlichen Kulten and Black Stone monolith seams.",
		"reply_title": "REPLY · CROSS PLAINS, TEXAS",
		"reply_tag": "Weird Tales Epistolary Circle",
		"reply_body": "\"Professor — If you are facing black monoliths or frozen stone older than man, von Junzt's Unausprechlichen Kulten names the exact strike-angle that splits them. Strike hard along the fault line and keep a blasting charge handy.\"\n\n[RELIC UNLOCKED: Black Stone Resonance (+25% Ice-Pick breach) · +1 Charge]",
		"boon_label": "Black Stone Resonance (+25% breach) · +1 Charge",
		"journal_summary": "Robert E. Howard's Cross Plains correspondence unlocked Black Stone Resonance (+25% Ice-Pick breach power).",
	},
}

const SPEC_ORDER: Array[String] = ["cartographer", "chemist", "photographer", "mountaineer"]

const SPECIALIZATIONS: Dictionary = {
	"cartographer": {
		"id": "cartographer",
		"name": "Cartographer's Kit",
		"short": "Cartographer",
		"desc": "Marks upper-gallery caches, extends sonar bearings, and adds +10 Insight.",
	},
	"chemist": {
		"id": "chemist",
		"name": "Chemist's Bandolier",
		"short": "Chemist",
		"desc": "Packs +1 Signal Flare and +1 Thermite/Salt Flare for hostile corridors.",
	},
	"photographer": {
		"id": "photographer",
		"name": "Photographer's Case",
		"short": "Photographer",
		"desc": "Packs +2 Magnesium Flashbulbs and +10% Headlamp Battery.",
	},
	"mountaineer": {
		"id": "mountaineer",
		"name": "Mountaineer's Rig",
		"short": "Mountaineer",
		"desc": "Packs +1 Kerosene Flask and +1 Blasting Charge for harsh terrain.",
	},
}


static func format_campus_date(day_index: int, period_index: int) -> String:
	var oct_day := START_OCT_DAY + maxi(0, day_index)
	var p_name: String = PERIOD_NAMES[clampi(period_index, 0, PERIOD_NAMES.size() - 1)]
	return "OCT %d, 1931 · %s" % [oct_day, p_name]


static func get_study_broadcasts(day_index: int) -> Array[Dictionary]:
	var ross_msg := "\"...Miskatonic Base, S.S. Arkham calling Northwing... Lake's boring party reports clear skies beyond Beardmore...\""
	if day_index == 1:
		ross_msg = "\"...S.S. Arkham urgent relay... Lake party reports fourteen barrel-shaped fossils... barometer dropping fast...\""
	elif day_index >= 2:
		ross_msg = "\"...S.S. Arkham calling Arkham... Lake's camp silent forty-eight hours... katabatic whiteout... relief charter requested immediately...\""
	return [
		{
			"freq": "720 kHz",
			"station": "BOSTON MARINE WEATHER",
			"body": "\"Cape Ann to Cape Cod: heavy October rain continuing through midnight, barometer falling. Small craft advisory from Newburyport past Devil's Reef.\"",
		},
		{
			"freq": "980 kHz",
			"station": "WARK ARKHAM EVENING CONCERT",
			"body": "Through a warm veil of vacuum-tube static, a solo cello and upright piano play a slow autumn nocturne from the Arkham Civic Hall.",
		},
		{
			"freq": "104.2 kHz",
			"station": "S.S. ARKHAM · ROSS ISLAND RELAY",
			"body": ross_msg,
		},
	]
