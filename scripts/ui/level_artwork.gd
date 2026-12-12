class_name LevelArtwork
extends RefCounted
## Data-driven vector SVG artwork library providing distinct panoramic thumbnails for all 5 levels and 20 stages.

static var _cache: Dictionary = {}


## Returns a cached crisp ImageTexture for a Main Level (`level_1`..`level_5`).
static func get_level_thumbnail(level_id: String) -> Texture2D:
	var key := "lvl_" + level_id
	if _cache.has(key):
		return _cache[key]
	var svg := _get_level_svg(level_id)
	var tex := UIEffects.make_svg_texture(svg, 2.0)
	_cache[key] = tex
	return tex


## Returns a cached crisp ImageTexture for any Stage (`level_X_stage_Y` or `artwork_id`).
static func get_stage_thumbnail(artwork_id: String) -> Texture2D:
	var key := "stg_" + artwork_id
	if _cache.has(key):
		return _cache[key]
	var svg := _get_stage_svg(artwork_id)
	var tex := UIEffects.make_svg_texture(svg, 2.0)
	_cache[key] = tex
	return tex


## Returns a cached treasure medallion SVG icon tinted for the level's Main Treasure.
static func get_treasure_icon(level_id: String) -> Texture2D:
	var key := "trs_" + level_id
	if _cache.has(key):
		return _cache[key]
	var accent := "#46D8C8"
	var gem := "#F6D87B"
	match level_id:
		"level_2":
			accent = "#F6D87B"
			gem = "#58B8FF"
		"level_3":
			accent = "#FFA94D"
			gem = "#FFE066"
		"level_4":
			accent = "#74E3FF"
			gem = "#B8F6FF"
		"level_5":
			accent = "#C87CFF"
			gem = "#FF7878"
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<circle cx="32" cy="32" r="27" fill="#0B142C" stroke="#E0B85A" stroke-width="2.4"/>
<circle cx="32" cy="32" r="22" fill="none" stroke="%s" stroke-opacity="0.45" stroke-width="1.2"/>
<path d="M16,38 L19,25 L26,33 L32,19 L38,33 L45,25 L48,38 Z" fill="#F2CB6B" stroke="#8F6922" stroke-width="1.4"/>
<rect x="16" y="38" width="32" height="6" rx="2" fill="#D5A645" stroke="#8F6922" stroke-width="1.2"/>
<polygon points="32,12 36,18 32,24 28,18" fill="%s"/>
<circle cx="24" cy="41" r="2" fill="%s"/>
<circle cx="32" cy="41" r="2.2" fill="#FFFFFF"/>
<circle cx="40" cy="41" r="2" fill="%s"/>
</svg>""" % [accent, gem, accent, accent]
	var tex := UIEffects.make_svg_texture(svg, 2.0)
	_cache[key] = tex
	return tex


static func _get_level_svg(level_id: String) -> String:
	match level_id:
		"level_1":
			return _wrap_frame("#091C22", "#14423C", """
<circle cx="118" cy="22" r="10" fill="#B8F6E8" fill-opacity="0.22"/>
<polygon points="0,84 18,46 38,84" fill="#0E342E"/>
<polygon points="104,84 126,42 144,84" fill="#0E342E"/>
<polygon points="22,84 42,38 62,84" fill="#174D43"/>
<polygon points="84,84 104,36 126,84" fill="#174D43"/>
<rect x="52" y="34" width="10" height="50" fill="#3B4E54"/>
<rect x="82" y="34" width="10" height="50" fill="#3B4E54"/>
<rect x="46" y="27" width="52" height="9" rx="2" fill="#52676D"/>
<rect x="55" y="42" width="3" height="22" fill="#46E2CC"/>
<rect x="86" y="42" width="3" height="22" fill="#46E2CC"/>
<polygon points="72,46 78,56 72,66 66,56" fill="#F5D372"/>
<circle cx="32" cy="26" r="1.6" fill="#F5D372"/>
<circle cx="98" cy="20" r="1.4" fill="#46E2CC"/>""")
		"level_2":
			return _wrap_frame("#0D1533", "#23356E", """
<circle cx="112" cy="22" r="12" fill="#DDE6FF" fill-opacity="0.2"/>
<path d="M0,74 Q72,64 144,74 L144,84 L0,84 Z" fill="#0B132B"/>
<rect x="24" y="36" width="16" height="40" fill="#1F2E5C"/>
<polygon points="22,36 32,20 42,36" fill="#324B8E"/>
<rect x="56" y="24" width="32" height="52" fill="#263970"/>
<polygon points="53,24 72,8 91,24" fill="#F2C864"/>
<rect x="104" y="32" width="16" height="44" fill="#1F2E5C"/>
<polygon points="102,32 112,17 122,32" fill="#324B8E"/>
<rect x="66" y="46" width="12" height="20" rx="6" fill="#0A1024"/>
<circle cx="72" cy="54" r="3.5" fill="#F4D37B"/>
<path d="M18,22 L20,25 L23,26 L20,27 L18,30 L16,27 L13,26 L16,25 Z" fill="#F4D37B"/>""")
		"level_3":
			return _wrap_frame("#291712", "#6A3B1E", """
<circle cx="72" cy="30" r="16" fill="#FFD166" fill-opacity="0.85"/>
<path d="M0,70 Q36,58 78,68 Q112,74 144,64 L144,84 L0,84 Z" fill="#8C4E24"/>
<polygon points="16,72 48,30 80,72" fill="#B56B30"/>
<polygon points="48,30 80,72 60,72" fill="#8C4E24"/>
<polygon points="66,74 102,26 136,74" fill="#CC7C38"/>
<polygon points="102,26 136,74 114,74" fill="#9E5A28"/>
<polygon points="22,74 26,38 30,74" fill="#E6AE52"/>
<polygon points="72,56 77,64 72,72 67,64" fill="#46D8C8"/>""")
		"level_4":
			return _wrap_frame("#091B33", "#1A4D70", """
<path d="M0,26 Q42,10 88,24 Q118,32 144,18 L144,32 Q108,42 74,30 Q36,20 0,36 Z" fill="#5EF2E4" fill-opacity="0.28"/>
<polygon points="0,84 28,28 58,84" fill="#1A4469"/>
<polygon points="28,28 40,52 24,50" fill="#B8ECFF"/>
<polygon points="48,84 82,20 116,84" fill="#235785"/>
<polygon points="82,20 96,46 74,44" fill="#DFF7FF"/>
<polygon points="94,84 124,36 144,84" fill="#1A4469"/>
<polygon points="72,54 79,63 72,74 65,63" fill="#7BE8FF" stroke="#E8FCFF" stroke-width="1"/>""")
		_:
			return _wrap_frame("#12091E", "#37174A", """
<circle cx="72" cy="30" r="18" fill="#B55CFF" fill-opacity="0.24"/>
<polygon points="18,84 26,24 38,84" fill="#241136"/>
<polygon points="106,84 118,24 126,84" fill="#241136"/>
<polygon points="48,84 56,16 72,38 88,16 96,84" fill="#2F1646"/>
<polygon points="62,84 72,48 82,84" fill="#140921"/>
<polygon points="72,50 77,60 72,70 67,60" fill="#FF758F"/>
<path d="M56,24 Q72,12 88,24" fill="none" stroke="#D99BFF" stroke-width="1.8"/>""")


static func _get_stage_svg(artwork_id: String) -> String:
	match artwork_id:
		"level_1_stage_1":
			return _wrap_frame("#091E20", "#184E44", """
<polygon points="14,84 26,34 38,84" fill="#103831"/>
<polygon points="106,84 118,34 130,84" fill="#103831"/>
<path d="M56,84 L66,46 L78,46 L88,84 Z" fill="#2D4A4E"/>
<rect x="48" y="34" width="8" height="38" fill="#465E64"/>
<rect x="88" y="34" width="8" height="38" fill="#465E64"/>
<circle cx="52" cy="31" r="4" fill="#F5C453"/>
<circle cx="92" cy="31" r="4" fill="#F5C453"/>""")
		"level_1_stage_2":
			return _wrap_frame("#061324", "#123452", """
<path d="M0,0 L144,0 L144,44 Q112,26 72,38 Q32,26 0,48 Z" fill="#0B2036"/>
<polygon points="24,84 32,46 40,84" fill="#40E8E0"/>
<polygon points="64,84 72,36 80,84" fill="#5FF5EE"/>
<polygon points="102,84 110,50 118,84" fill="#40E8E0"/>
<polygon points="56,0 60,22 64,0" fill="#2BB8C4"/>
<polygon points="86,0 90,18 94,0" fill="#2BB8C4"/>""")
		"level_1_stage_3":
			return _wrap_frame("#181512", "#473D2B", """
<rect x="22" y="28" width="10" height="56" fill="#635A49"/>
<rect x="46" y="28" width="10" height="56" fill="#635A49"/>
<rect x="88" y="28" width="10" height="56" fill="#635A49"/>
<rect x="112" y="28" width="10" height="56" fill="#635A49"/>
<rect x="16" y="20" width="112" height="10" fill="#7D725D"/>
<circle cx="54" cy="48" r="6" fill="#F5B841"/>
<path d="M90,42 A6,6 0 1,0 90,54 A4,5 0 1,1 90,42 Z" fill="#66E3D5"/>""")
		"level_1_stage_4":
			return _wrap_frame("#101D26", "#2E4A3F", """
<rect x="52" y="54" width="40" height="12" fill="#6D5F43"/>
<rect x="40" y="66" width="64" height="18" fill="#524834"/>
<polygon points="72,18 84,36 72,52 60,36" fill="#46E2CC" stroke="#F6D87B" stroke-width="2"/>
<circle cx="72" cy="36" r="18" fill="#46E2CC" fill-opacity="0.16"/>""")
		"level_2_stage_1":
			return _wrap_frame("#0F1936", "#23396B", """
<rect x="24" y="44" width="32" height="40" fill="#33436E"/>
<polygon points="20,44 40,26 60,44" fill="#4A5D8F"/>
<rect x="84" y="48" width="36" height="36" fill="#2B3A61"/>
<polygon points="80,48 102,30 124,48" fill="#445785"/>
<rect x="36" y="58" width="8" height="12" fill="#F4C75C"/>""")
		"level_2_stage_2":
			return _wrap_frame("#090F24", "#1B2954", """
<path d="M32,84 L32,42 A40,34 0 0,1 112,42 L112,84 Z" fill="#060A18" stroke="#4D6196" stroke-width="4"/>
<circle cx="38" cy="48" r="4" fill="#F5A638"/>
<circle cx="106" cy="48" r="4" fill="#F5A638"/>
<path d="M56,84 L66,54 L78,54 L88,84 Z" fill="#273663"/>""")
		"level_2_stage_3":
			return _wrap_frame("#101836", "#2B3F7A", """
<rect x="24" y="34" width="96" height="50" fill="#25345E"/>
<rect x="24" y="24" width="14" height="10" fill="#354B85"/>
<rect x="52" y="24" width="14" height="10" fill="#354B85"/>
<rect x="80" y="24" width="14" height="10" fill="#354B85"/>
<rect x="106" y="24" width="14" height="10" fill="#354B85"/>
<rect x="62" y="52" width="20" height="32" rx="10" fill="#0B1228"/>""")
		"level_2_stage_4":
			return _wrap_frame("#141936", "#3E3669", """
<rect x="44" y="58" width="56" height="26" fill="#4B3E61"/>
<path d="M46,48 L50,26 L61,38 L72,20 L83,38 L94,26 L98,48 Z" fill="#F7D36A" stroke="#9A7120" stroke-width="1.6"/>
<circle cx="72" cy="39" r="3.5" fill="#46D8C8"/>""")
		"level_3_stage_1":
			return _wrap_frame("#2E1911", "#784421", """
<path d="M0,66 Q72,54 144,68 L144,84 L0,84 Z" fill="#B56D33"/>
<polygon points="40,72 45,26 50,72" fill="#E3A952"/>
<polygon points="94,74 99,32 104,74" fill="#D49442"/>
<circle cx="72" cy="24" r="10" fill="#FFE073"/>""")
		"level_3_stage_2":
			return _wrap_frame("#24120C", "#5E3219", """
<path d="M0,0 L144,0 L144,84 L110,84 Q108,34 72,32 Q36,34 34,84 L0,84 Z" fill="#472412"/>
<ellipse cx="72" cy="54" rx="22" ry="6" fill="#F4B74E" fill-opacity="0.35"/>
<polygon points="68,42 76,42 72,26" fill="#FFD166"/>""")
		"level_3_stage_3":
			return _wrap_frame("#26150E", "#6B3D1C", """
<polygon points="24,78 72,18 120,78" fill="#C47D39"/>
<polygon points="72,18 120,78 88,78" fill="#8C5121"/>
<rect x="63" y="54" width="18" height="24" fill="#24130A"/>
<circle cx="72" cy="38" r="5" fill="#FFE066"/>""")
		"level_3_stage_4":
			return _wrap_frame("#28170D", "#784C1E", """
<rect x="46" y="56" width="52" height="28" fill="#6E4920"/>
<ellipse cx="72" cy="36" rx="14" ry="18" fill="#FFD166" stroke="#99641B" stroke-width="2"/>
<path d="M58,36 L86,36 M72,18 L72,54" stroke="#7A4C10" stroke-width="1.8"/>
<circle cx="72" cy="30" r="3" fill="#46D8C8"/>""")
		"level_4_stage_1":
			return _wrap_frame("#091C33", "#1A4D73", """
<polygon points="18,84 32,32 46,84" fill="#1D4A6B"/>
<polygon points="24,52 32,32 40,52" fill="#DDF7FF"/>
<polygon points="96,84 112,28 128,84" fill="#1D4A6B"/>
<polygon points="103,50 112,28 121,50" fill="#DDF7FF"/>
<path d="M0,22 Q72,8 144,24" fill="none" stroke="#64F7DE" stroke-width="4" stroke-opacity="0.45"/>""")
		"level_4_stage_2":
			return _wrap_frame("#07182B", "#14486E", """
<polygon points="18,84 32,36 46,84" fill="#6AD8F5" fill-opacity="0.6"/>
<polygon points="96,84 112,32 128,84" fill="#6AD8F5" fill-opacity="0.6"/>
<path d="M22,60 Q72,46 122,60 L122,68 Q72,54 22,68 Z" fill="#B5F2FF"/>""")
		"level_4_stage_3":
			return _wrap_frame("#0B1B36", "#214E7D", """
<rect x="48" y="34" width="48" height="50" fill="#2A5E91"/>
<polygon points="44,34 56,14 68,34" fill="#8AE6FF"/>
<polygon points="60,34 72,10 84,34" fill="#B8F4FF"/>
<polygon points="76,34 88,14 100,34" fill="#8AE6FF"/>
<rect x="64" y="56" width="16" height="28" rx="8" fill="#0B1930"/>""")
		"level_4_stage_4":
			return _wrap_frame("#0A1D36", "#1F547D", """
<rect x="48" y="58" width="48" height="26" fill="#295982"/>
<polygon points="72,18 88,34 72,54 56,34" fill="#7CEBFF" stroke="#FFFFFF" stroke-width="1.6"/>
<polygon points="72,24 80,34 72,46 64,34" fill="#DDFBFF"/>""")
		"level_5_stage_1":
			return _wrap_frame("#13091F", "#2D1645", """
<path d="M26,84 L32,36 L20,22 M32,36 L44,24" fill="none" stroke="#4D296E" stroke-width="4" stroke-linecap="round"/>
<path d="M114,84 L108,34 L96,22 M108,34 L122,20" fill="none" stroke="#4D296E" stroke-width="4" stroke-linecap="round"/>
<circle cx="72" cy="36" r="14" fill="#FF6B8B" fill-opacity="0.22"/>""")
		"level_5_stage_2":
			return _wrap_frame("#0F081A", "#2A123E", """
<rect x="28" y="20" width="88" height="64" fill="#1B0D2B"/>
<rect x="44" y="36" width="8" height="48" fill="#0C0514"/>
<rect x="68" y="36" width="8" height="48" fill="#0C0514"/>
<rect x="92" y="36" width="8" height="48" fill="#0C0514"/>
<circle cx="36" cy="40" r="3.5" fill="#FF7B54"/>
<circle cx="108" cy="40" r="3.5" fill="#FF7B54"/>""")
		"level_5_stage_3":
			return _wrap_frame("#170924", "#3E1854", """
<polygon points="36,84 56,48 88,48 108,84" fill="#2B1240"/>
<path d="M52,32 Q72,12 92,32 L84,42 Q72,28 60,42 Z" fill="#C97BFF"/>
<circle cx="64" cy="28" r="2.2" fill="#FF6B8B"/>
<circle cx="80" cy="28" r="2.2" fill="#FF6B8B"/>""")
		_:
			return _wrap_frame("#1B0A29", "#4A1B61", """
<rect x="46" y="58" width="52" height="26" fill="#32134A"/>
<polygon points="72,16 86,36 72,54 58,36" fill="#FF6E8A" stroke="#F7D36A" stroke-width="2"/>
<polygon points="72,24 78,36 72,46 66,36" fill="#FFE084"/>""")


static func _wrap_frame(top_hex: String, bot_hex: String, body_svg: String) -> String:
	return """<svg xmlns="http://www.w3.org/2000/svg" width="144" height="84" viewBox="0 0 144 84">
<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
<stop offset="0%%" stop-color="%s"/>
<stop offset="100%%" stop-color="%s"/>
</linearGradient>
<clipPath id="clip">
<rect x="2" y="2" width="140" height="80" rx="6"/>
</clipPath>
</defs>
<g clip-path="url(#clip)">
<rect x="2" y="2" width="140" height="80" fill="url(#sky)"/>
%s
</g>
<rect x="2" y="2" width="140" height="80" rx="6" fill="none" stroke="#C9A24D" stroke-opacity="0.7" stroke-width="1.5"/>
</svg>""" % [top_hex, bot_hex, body_svg]
