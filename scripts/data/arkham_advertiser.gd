class_name ArkhamAdvertiser
extends RefCounted
## 1931 Narrative Pack for Notes from the Northwing (H. P. Lovecraft,
## Clark Ashton Smith & Robert E. Howard canon):
##   - 15 Arkham Advertiser front-page ending dispatches
##   - 12 elevated catwalk field notes (Chapters V-VIII)

const DISPATCHES := {
	"escape": {
		"dateline": "Nov 1931",
		"headline": "MISKATONIC EXPEDITION RETURNS FROM ROSS ICE SHELF; DR. LAKE'S CAMP REPORTED LOST IN GALE",
		"body": "The survivors arrived at South Station under heavy police guard, refusing all interviews while faculty assistants transferred thirty-seven padlocked brass specimen crates directly into the Orne Library sub-vaults. Dr. Pabodie cited severe blizzards for the catastrophic loss of the secondary drill team, though campus porters noted every crate remained banded with cold-welded zinc strips and stenciled with warning marks not found in any standard biological index.",
	},
	"sea_true": {
		"dateline": "Dec 1931",
		"headline": "AIRCRAFT ABANDONED AT FOOTHILLS; SEISMOGRAPHS REGISTER ANOMALOUS CAVERN TREMORS",
		"body": "Geological survey aircraft NX-211 was discovered stripped of fuel and instruments at the sheer basalt base of the nameless trans-polar range, its runners sheared clean by deliberate descent into the ice fissures. Miskatonic instruments recorded rhythmic micro-seismic pulses matching deep-water tidal surges four thousand feet beneath the continental bedrock, where subterranean currents run black and phosphorescent through channels no maritime bureau has ever chartered.",
	},
	"insight": {
		"dateline": "Jan 1932",
		"headline": "POLAR AVIATORS REPORT 'CYCLOPAEAN MIRAGE' BEYOND 85TH PARALLEL; FACULTY DECLINES COMMENT",
		"body": "Aerial navigators returning from the magnetic interior report a wall of impossible violet crags towering above the storm-line, carved into stepped prisms that defied optical perspective. Field assistant Douglas abandoned his flight goggles and walked forward into the howling, five-pointed mountain pass while the Dornier's engines were still idling, leaving only his frozen ledger opened to a single line: 'The angles are living, and they require no sun.'",
	},
	"miskatonic_guardian": {
		"dateline": "Oct 1932",
		"headline": "POWER RESTORED TO NORTHWING HALL AFTER MIDNIGHT SURGE; ORNE LIBRARY VAULT INTACT",
		"body": "A violent magnetic disturbance centered over the university quadrangle blew sixty heavy porcelain fuse blocks at midnight, casting the campus into total darkness until dawn. University watchman Enoch Marsh remained barricaded inside the Restricted Stack with a double-barreled ten-gauge shotgun and two cans of kerosene, ensuring that the iron gate of the Wormius folio vault stayed chained against whatever was scratching behind the slate wainscoting.",
	},
	"innsmouth_escape": {
		"dateline": "Feb 1933",
		"headline": "FEDERAL TREASURY AGENTS RAID INNSMOUTH WATERFRONT FOLLOWING ANONYMOUS ARKHAM WIRE",
		"body": "Over two score federal agents armed with Browning automatics swarmed the crumbling wharves and decaying tenements of the lower Manuxet following a midnight escape over the slate roofs of the Gilman House. By dawn, naval cutters were dropping depth charges into the deep water off Devil's Reef, rattling windows as far inland as Rowley while greasy black scum rose to choke the salt-marsh flats.",
	},
	"innsmouth_bargain": {
		"dateline": "Mar 1933",
		"headline": "ARKHAM SCHOLAR RESIGNS CHAIR; LAST SEEN BOARDING BUS FOR NEWBURYPORT COAST",
		"body": "The Department of Ancient History declared an emergency vacancy this morning after the department head vacated his lodgings, leaving only his tenure keys and a heavy, foreign-wrought gold tiara resting upon his correspondence blotter. Longshoremen on the late run out of Newburyport observed a tall figure wrapped in a woolen duster disembark at the deserted Marsh Wharf causeway, wading waist-deep into the cold outgoing tide without once looking back toward shore.",
	},
	"dunwich_banished": {
		"dateline": "Sep 1933",
		"headline": "LIGHTNING STRIKES SENTINEL HILL TABLE-STONE; DUNWICH FARMERS REPORT STRANGE THUNDER",
		"body": "Dr. Armitage and two senior colleagues returned to Arkham early yesterday morning bearing scorched, grease-spotted Latin notebooks and three emptied glass carboys that reeked of sulfur and pulverized calcined bone. Behind them in the upper hills, a swath thirty feet wide had been crushed clean through the birch timber and rhododendron thickets, terminating at an altar-slab split cleanly in half by what witnesses swore was thunder falling upward from the earth.",
	},
	"dunwich_legacy": {
		"dateline": "Oct 1933",
		"headline": "MISKATONIC EXPEDITION OVERDUE IN NORTH-CENTRAL HILLS; WHATELEY RUIN FOUND UNDISTURBED",
		"body": "A relief party sent to inspect the abandoned Whateley farmhouse found the faculty camp pitched in the weed-choked yard, its field cots neat and its hurricane lanterns burned dry down to their blackened wicks. The third stanza of the Dee incantation remained half-chalked across the weathered porch floorboards, while throughout the entire upper valley not a single whip-poor-will called through the unnatural, suffocating autumn twilight.",
	},
	"hyperborea_threshold": {
		"dateline": "Nov 1934",
		"headline": "GLACIOLOGISTS SEAL NORTHERN PASS AFTER 'UNEXPLAINED SUB-GLACIAL COLLAPSE'",
		"body": "A team operating beneath the northern rim dynamited their own exploratory drift yesterday afternoon after uncovering a monolithic basalt arch buried under three hundred vertical feet of glacial drift. Two scholars escorted a lead-lined trunk directly to the President's office containing charcoal rubbings of Eibon's glyphs—script identical to texts cataloged in the Commoriom fragments, which local authorities immediately classified under university seal.",
	},
	"hyperborea_sleeper": {
		"dateline": "Dec 1934",
		"headline": "EXPEDITION RADIO GOES SILENT AT HIGH LATITUDE; FINAL TRANSMISSION CITES 'BLACK STONE UNDER ICE'",
		"body": "The high-frequency radio relay at the northern perimeter cut out abruptly at midnight during a broadcast detailing a subterranean hall paved with oily, jet-black flags far beneath the permafrost. The operator's dying message described a colossal, furred shape dozing upon an ebony seat, while behind the crackle of static the listening station in Boston logged five minutes of low, rhythmic breathing that shook the needle off the transcription drum.",
	},
	"black_stone_shattered": {
		"dateline": "Jun 1935",
		"headline": "UNUSUAL TREMOR IN HUNGARIAN HIGHLANDS TOPPLES OTTOMAN-ERA MONOLITH",
		"body": "A localized geological rupture centered on the crest above Stregoicavar shattered the ancient, octagonal black obelisk that has loomed over the valley since before the Turkish invasions. Shepherds found the surrounding turf blackened and greasy, validating the obscure passages in von Junzt's suppressed Unaussprechlichen Kulten regarding the subterranean hollows that wait beneath the crag.",
	},
	"black_stone_vision": {
		"dateline": "Jul 1935",
		"headline": "AMERICAN ACADEMIC MISSING NEAR STREGOICAVAR; LOCAL SHEPHERDS REFUSE TO ASCEND RIDGE",
		"body": "Gendarmes have suspended their search along the high forested ridge above Stregoicavar after discovering the missing Arkham ethnologist's field kit resting abandoned fifty paces from the shattered monolith. His field diary lay open on the wet pine needles, filled with frenzied graphite drawings of goat-horned dancers and a single final margin notation: 'The fire is lit on the mountain, and the old blood does not sleep.'",
	},
	"dean_of_northwing": {
		"dateline": "Oct 1935",
		"headline": "MISKATONIC APPOINTS NEW DEAN OF THE NORTHWING; ARCHIVAL WING SEALED TO UNDERGRADUATES",
		"body": "The Board of Trustees formally installed a new director over the Department of Rare Antiquities this morning, instantly revoking all student and visiting-scholar access to the Northwing archival annex. Behind the newly iron-reinforced oak doors hangs a single vast map linked with red twine connecting Antarctica, Commoriom, Dunwich, and Stregoicavar, overseen by a scholar who now holds every iron key in the university collection.",
	},
	"cold": {
		"dateline": "Winter 1931-1935",
		"headline": "SEARCH PARTY RECOVERS EXPEDITION JOURNAL IN SNOWDRIFT; THERMOMETER FROZEN AT MINUS SIXTY",
		"body": "A ski patrol dispatched along the glacial margin recovered an expedition pack half-buried in a drift beside the crushed frame of a paraffin field stove. Inside the frozen oilcloth roll, the surveyor's stiffened fingers remained clenched around a calibrated brass compass whose needle spun erratically in circles, pointing down into the bedrock rather than magnetic north.",
	},
	"madness": {
		"dateline": "1931-1935",
		"headline": "FACULTY FELLOW ADMITTED TO ARKHAM SANITARIUM FOLLOWING 'ACUTE NERVOUS COLLAPSE'",
		"body": "Orderlies at the Arkham Sanitarium admitted a former Miskatonic field researcher late last night under heavy physical restraint following an uncontrollable outbreak of violence in his study. The patient had scraped the wallpaper down to the bare lath with his fingernails to gouge out non-Euclidean five-pointed stars, repeatedly screaming that the corners of the room were opening like eyelids to let the cold wind through.",
	},
}

const CATWALK_NOTES := {
	5: [
		{
			"title": "Refinery Catwalk Overlooking Tide-Gate",
			"body": "The green, sulfurous scum from the Marsh sluices pools twenty feet below this rusted iron gangway, swirling against the submerged pilings like clotted oil. Whenever the ocean tide forces the heavy oak gate open, something broad and pale breaks the surface of the brackish foam, churning the water with a heavy, deliberate stroke that belongs to no Atlantic fish.",
		},
		{
			"title": "Gilman House Fire-Escape Landing",
			"body": "From this third-floor iron grating, the rotting mansard roofs of Innsmouth stretch down to the harbor like broken teeth against the gray Atlantic fog. The uncurtained garret windows directly opposite show no furniture or lamps, yet shadows with broad, crouching shoulders keep pacing across the bare pine floorboards in rhythm with the bell buoy off Devil's Reef.",
		},
		{
			"title": "Marsh Wharf Crane Gantry",
			"body": "This counterweighted cargo boom hangs over forty feet of dark, oily water where the Manuxet current cuts out past the harbor light. The crates hoisted out of the dories carry no shipping tags or customs stamps, but the brine leaking from their slatted seams smells of rotting bladder-wrack and a heavy, coppery musk that makes the harbor gulls scream and bank away from the pier.",
		},
	],
	6: [
		{
			"title": "Whateley Hayloft Beam",
			"body": "This high timber crossbeam creaks underfoot, slick with a colorless, viscous slime that drips continuously onto the splintered planks thirty feet below. Down in the darkness, the missing partition walls have left a vast, cavernous pen where the flooring is bowed inward, grooved with monstrous suction scars three feet wide that lead toward the sealed rear doors.",
		},
		{
			"title": "Cold Spring Glen Trestle",
			"body": "The narrow timber bridge sways above the gorge, suspended over a choked ravine where the sunlight never reaches the creek bed even at high noon. A warm, rank draft rises constantly from the subterranean fissure below, carrying the sulfurous stench of stagnant pools and an intermittent sucking noise that causes the nesting whip-poor-wills to flutter and chatter in terror.",
		},
		{
			"title": "Sentinel Hill Overhang Ledge",
			"body": "From this granite shelf, the wind howls across the flattened birches that mark the thing's track down the slope toward the village. The great table-stone on the crest above is scorched black around its perimeter, smelling faintly of nitric acid and ancient char, while the deep, bowl-like gouges in the stone still pool with rainwater that refuses to freeze in the October frost.",
		},
	],
	7: [
		{
			"title": "Ice-Bridge Above the Basalt Chasm",
			"body": "This frozen arch spans an abyss of utter blackness, suspended between the vertical basalt cliffs of Voormithadreth where no snow clings to the greasy, polished stone. Far below in the gulf, rhythmic vibrations rise through the permafrost, accompanied by a faint, sickly scent of stale civet and warm, subterranean bat-dung from the caverns where Tsathoggua sits in twilight.",
		},
		{
			"title": "Eibon's Fallen Aqueduct Span",
			"body": "The cyclopean masonry of this ruined conduit hangs over the sunken terraces of ruined Commoriom, its basalt keystones fitted without mortar in angles that tire the human eye. Carved into the frost-rimed underside are glyphs from the primordial Hyperborean tongue, each character cut two inches deep and smeared with a petrified, tar-like substance that still numbs the bare fingers.",
		},
		{
			"title": "Voormithadreth Crevasse Walk",
			"body": "This narrow ledge skirts a fathomless crevasse where the glacial cap has split against the volcanic roots of the ancient mountain. Through the cleft drifts a thin, pale vapor that smells of dried myrrh and stagnant subterranean lakes, while from the dark ledges below comes the soft, dry scraping of webbed claws shifting across cold basalt.",
		},
	],
	8: [
		{
			"title": "Broken Ottoman Watchtower Rampart",
			"body": "The shattered parapet looks down over the pine-clad ravines of the Hungarian highlands, where the mist lies trapped in the gorge like wool. Two hundred feet below, the black, octagonal monolith thrusts out of the clearing like an obscene thumb, casting an unnatural shadow that falls toward the setting sun rather than away from it.",
		},
		{
			"title": "Pine-Timber Ravine Footbridge",
			"body": "This swaying span of hand-hewn logs bridges the dry ravine that the village shepherds refuse to cross after the vesper bell has rung. The pine trunks beneath the footing are scored with claw marks six feet above the soil, and the wind draws a shrill, pipe-like whistle through the rock clefts that mimics the tune the Ottoman chroniclers wrote of before their garrison was butchered.",
		},
		{
			"title": "Stregoicavar Ridge Parapet",
			"body": "Standing upon the dizzying stone rampart that rings the high crest, the entire dark amphitheater of the mountain forest opens below in the moonlight. The circular clearing around the Black Stone shows no growth of grass or fern, only bare, trampled earth packed hard by the rhythmic tread of feet that left no prints of leather or iron shoe upon the dirt.",
		},
	],
}


static func format_ending_dispatch(kind: String, fallback_body: String = "") -> String:
	if not DISPATCHES.has(kind):
		return fallback_body
	var d: Dictionary = DISPATCHES[kind]
	return "THE ARKHAM ADVERTISER (%s)\n%s\n\n%s" % [String(d["dateline"]), String(d["headline"]), String(d["body"])]


static func get_catwalk_note(chapter: int, idx: int) -> Dictionary:
	if not CATWALK_NOTES.has(chapter):
		return {}
	var list: Array = CATWALK_NOTES[chapter]
	if idx < 0 or idx >= list.size():
		return {}
	return list[idx]
