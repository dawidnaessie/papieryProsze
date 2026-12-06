class_name PixelArtGenerator
extends RefCounted
## Proceduralny generator tekstur pixel-art (Image + ImageTexture, filtr Nearest).
## Generuje niskorozdzielcze sprite'y (48x56 portret, 160x100 okienko, 140x90 skaner RTG),
## które w trybie 1280x720 canvas_items są skalowane ostro (2x-3x) bez rozmycia.

const PAL_BLACK := Color(0.063, 0.071, 0.078, 1.0)       # #101214
const PAL_STEEL_DARK := Color(0.118, 0.133, 0.141, 1.0)  # #1e2224
const PAL_STEEL_MID := Color(0.204, 0.231, 0.243, 1.0)   # #343b3e
const PAL_STEEL_LIGHT := Color(0.361, 0.400, 0.408, 1.0) # #5c6668
const PAL_OLIVE_DARK := Color(0.129, 0.157, 0.114, 1.0)  # #21281d
const PAL_OLIVE_MID := Color(0.216, 0.259, 0.188, 1.0)   # #374230
const PAL_OLIVE_LIGHT := Color(0.408, 0.471, 0.345, 1.0) # #687858
const PAL_PAPER_CREAM := Color(0.890, 0.855, 0.757, 1.0) # #e3dac1
const PAL_PAPER_SHADE := Color(0.749, 0.702, 0.588, 1.0) # #bfb396
const PAL_WHITE_OFF := Color(0.949, 0.937, 0.902, 1.0)   # #f2efe6
const PAL_SKY_SLATE := Color(0.243, 0.290, 0.322, 1.0)   # #3e4a52
const PAL_NAVY_COVER := Color(0.106, 0.161, 0.259, 1.0)  # #1b2942
const PAL_RED_MUTED := Color(0.612, 0.169, 0.157, 1.0)   # #9c2b28
const PAL_RED_BRIGHT := Color(0.851, 0.267, 0.212, 1.0)  # #d94436
const PAL_GREEN_MUTED := Color(0.165, 0.431, 0.231, 1.0) # #2a6e3b
const PAL_AMBER_GOLD := Color(0.831, 0.620, 0.165, 1.0)  # #d49e2a

# Paleta prawdziwego skanera RTG
const XRAY_BG := Color(0.035, 0.059, 0.078, 1.0)
const XRAY_GRID := Color(0.071, 0.149, 0.188, 1.0)
const XRAY_CASE_FILL := Color(0.067, 0.125, 0.165, 1.0)
const XRAY_CASE_EDGE := Color(0.267, 0.580, 0.686, 1.0)
const XRAY_ORG_BASE := Color(0.910, 0.478, 0.110, 1.0)   # Organiczne: pomarańcz
const XRAY_ORG_DARK := Color(0.667, 0.298, 0.055, 1.0)
const XRAY_ORG_LIGHT := Color(1.000, 0.710, 0.290, 1.0)
const XRAY_ELEC_BASE := Color(0.157, 0.722, 0.353, 1.0)  # Elektronika/tworzywa: zieleń
const XRAY_ELEC_DARK := Color(0.082, 0.431, 0.204, 1.0)
const XRAY_ELEC_LIGHT := Color(0.451, 0.910, 0.576, 1.0)
const XRAY_METAL_BASE := Color(0.125, 0.369, 0.745, 1.0) # Gęsty metal: ciemnoniebieski/cyjan
const XRAY_METAL_DARK := Color(0.067, 0.204, 0.478, 1.0)
const XRAY_METAL_LIGHT := Color(0.365, 0.784, 0.961, 1.0)

static var _cache: Dictionary = {}


static func get_portrait_texture(portrait_id: String, monochrome_dither: bool = false, archetype: int = 0) -> ImageTexture:
	var key := "portrait48_%s_%s_a%d" % [portrait_id, "mono" if monochrome_dither else "col", archetype]
	if _cache.has(key):
		return _cache[key]

	var w := 48
	var h := 56
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	if portrait_id.is_empty():
		var empty_tex := ImageTexture.create_from_image(img)
		_cache[key] = empty_tex
		return empty_tex

	if monochrome_dither:
		img.fill(PAL_PAPER_CREAM)

	var hval := _hash_id(portrait_id)
	var is_female := portrait_id.contains("_f_") or (portrait_id.contains("mismatch") and (hval % 2 == 1))

	var skin_pal: Array[Color] = [
		Color(0.89, 0.75, 0.64),
		Color(0.82, 0.65, 0.54),
		Color(0.75, 0.58, 0.47),
	]
	var hair_pal: Array[Color] = [
		PAL_BLACK,
		Color(0.32, 0.21, 0.14),
		Color(0.55, 0.44, 0.25),
		PAL_STEEL_LIGHT,
	]
	var coat_pal: Array[Color] = [
		PAL_NAVY_COVER,
		PAL_OLIVE_MID,
		PAL_RED_MUTED,
		PAL_STEEL_MID,
		PAL_OLIVE_DARK,
	]

	var skin := skin_pal[hval % skin_pal.size()]
	var skin_dark := skin.darkened(0.22)
	var hair := hair_pal[(hval >> 3) % hair_pal.size()]
	var hair_dark := hair.darkened(0.28)
	var coat := coat_pal[(hval >> 6) % coat_pal.size()]
	var coat_dark := coat.darkened(0.28)

	# Ramiona i kurtka (2-tonowe cieniowanie)
	for y in range(37, h):
		var half_w := mini(22, 11 + (y - 37) * 2)
		for x in range(24 - half_w, 24 + half_w):
			var c := coat_dark if x > 29 or y == 37 else coat
			_set_px(img, x, y, c)
		_set_px(img, 24 - half_w, y, PAL_BLACK)
		_set_px(img, 24 + half_w - 1, y, PAL_BLACK)

	# Kołnierz
	for i in range(7):
		_set_px(img, 19 + i, 38 + i / 2, PAL_PAPER_SHADE)
		_set_px(img, 28 - i, 38 + i / 2, PAL_PAPER_SHADE)

	# Szyja
	_fill_rect_px(img, 20, 31, 8, 7, skin_dark)

	# Długie włosy z tyłu dla wariantów żeńskich
	if is_female:
		_fill_ellipse_px(img, 24.0, 20.0, 13.0, 12.0, hair_dark)
		_fill_rect_px(img, 12, 21, 24, 15, hair_dark)

	# Głowa (2-tonowe cieniowanie)
	var head_rx := 10.2 if not is_female else 9.4
	var head_ry := 12.0
	for y in range(7, 35):
		for x in range(11, 37):
			var dx := (float(x) - 23.5) / head_rx
			var dy := (float(y) - 20.5) / head_ry
			var dist := dx * dx + dy * dy
			if dist <= 1.0:
				var is_edge := dist > 0.80
				var col := PAL_BLACK if is_edge else (skin_dark if (dx > 0.35 or dy > 0.55) else skin)
				_set_px(img, x, y, col)

	# Czapka zimowa / uszanka lub fryzura
	var hat_roll := (hval >> 15) % 4
	var hair_style := (hval >> 9) % 3
	if hat_roll == 0:
		_fill_rect_px(img, 13, 4, 22, 8, coat_dark)
		_fill_rect_px(img, 14, 10, 20, 4, coat)
		_draw_rect_outline_px(img, 13, 4, 22, 10, PAL_BLACK)
	elif hair_style != 2 or is_female:
		_fill_ellipse_px(img, 23.5, 11.0, 10.6, 5.0, hair)
		if hair_style == 1:
			_fill_rect_px(img, 14, 9, 11, 5, hair_dark)

	# Brwi i oczy
	_fill_rect_px(img, 17, 17, 5, 1, hair_dark)
	_fill_rect_px(img, 26, 17, 5, 1, hair_dark)
	_fill_rect_px(img, 18, 19, 2, 2, PAL_BLACK)
	_fill_rect_px(img, 28, 19, 2, 2, PAL_BLACK)

	# Okulary
	if ((hval >> 11) % 3) == 0:
		_draw_rect_outline_px(img, 16, 18, 6, 4, PAL_BLACK)
		_draw_rect_outline_px(img, 26, 18, 6, 4, PAL_BLACK)
		_fill_rect_px(img, 22, 19, 4, 1, PAL_BLACK)

	# Nos i usta
	_fill_rect_px(img, 23, 21, 2, 4, skin_dark)
	_fill_rect_px(img, 21, 27, 6, 1, PAL_RED_MUTED)

	# Zarost dla części wariantów męskich
	if not is_female and ((hval >> 13) % 2) == 1:
		for y in range(25, 32):
			for x in range(16, 32):
				if ((x + y) % 2) == 0 and img.get_pixel(x, y).a > 0.5:
					var dx := (float(x) - 23.5) / head_rx
					var dy := (float(y) - 20.5) / head_ry
					if dx * dx + dy * dy < 0.80:
						_set_px(img, x, y, hair_dark)

	# Akcesoria i mimika wg archetypu (Faza 6)
	match archetype:
		1:
			# VIP Biznesmen: garnitur, złoty łańcuch, okulary przeciwsłoneczne, pewny uśmiech
			_fill_rect_px(img, 23, 39, 2, 16, PAL_RED_MUTED)
			for gx in range(17, 32, 2):
				_set_px(img, gx, 40 + absi(gx - 24) / 3, PAL_AMBER_GOLD)
				_set_px(img, gx + 1, 41 + absi(gx - 24) / 3, PAL_AMBER_GOLD)
			_fill_rect_px(img, 15, 18, 7, 4, PAL_BLACK)
			_fill_rect_px(img, 26, 18, 7, 4, PAL_BLACK)
			_fill_rect_px(img, 22, 19, 4, 1, PAL_BLACK)
			_set_px(img, 16, 19, PAL_WHITE_OFF)
			_set_px(img, 27, 19, PAL_WHITE_OFF)
			_set_px(img, 27, 26, PAL_RED_MUTED)
		2:
			# Zdesperowana Babcia / Rodzina: chusta na głowie i zmartwiona mina
			_fill_rect_px(img, 10, 5, 28, 6, PAL_RED_MUTED)
			_fill_rect_px(img, 10, 11, 4, 22, PAL_RED_MUTED)
			_fill_rect_px(img, 34, 11, 4, 22, PAL_RED_MUTED)
			_fill_rect_px(img, 14, 31, 20, 6, PAL_RED_MUTED)
			_draw_rect_outline_px(img, 10, 5, 28, 32, PAL_BLACK)
			_set_px(img, 17, 16, hair_dark)
			_set_px(img, 30, 16, hair_dark)
			_set_px(img, 20, 28, PAL_RED_MUTED)
			_set_px(img, 27, 28, PAL_RED_MUTED)
		3:
			# Nerwowy Przemytnik: czapka z daszkiem i krople potu na czole
			_fill_rect_px(img, 13, 4, 22, 7, PAL_NAVY_COVER)
			_fill_rect_px(img, 12, 9, 27, 3, PAL_BLACK)
			_fill_rect_px(img, 31, 13, 2, 3, Color(0.42, 0.80, 0.96))
			_fill_rect_px(img, 14, 15, 1, 2, Color(0.42, 0.80, 0.96))
			_fill_rect_px(img, 20, 27, 8, 1, PAL_BLACK)
		4:
			# Cwaniak / Fałszerz: blizna na policzku i krzywy uśmiech
			for s in range(5):
				_set_px(img, 28 + s, 21 + s, PAL_RED_MUTED)
			_set_px(img, 27, 26, PAL_BLACK)
			_set_px(img, 28, 25, PAL_BLACK)
		5:
			# Tajny Kontroler: futrzany/wysoki kołnierz i surowe spojrzenie
			_fill_rect_px(img, 13, 35, 22, 6, PAL_STEEL_MID)
			_draw_rect_outline_px(img, 13, 35, 22, 6, PAL_BLACK)
			_fill_rect_px(img, 16, 17, 6, 2, PAL_BLACK)
			_fill_rect_px(img, 26, 17, 6, 2, PAL_BLACK)

	if monochrome_dither:
		_apply_bayer_monochrome_dither(img, w, h)
		_draw_circle_outline_px(img, 40, 48, 5, PAL_NAVY_COVER)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_booth_background_texture(w: int = 160, h: int = 100) -> ImageTexture:
	var key := "booth_bg_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var horizon_y := int(h * 0.58)

	# Zachmurzone niebo z ditheringiem Bayer 2x2
	for y in range(horizon_y):
		var ratio := float(y) / float(maxi(1, horizon_y))
		for x in range(w):
			var bayer := _bayer2x2(x, y)
			var col := PAL_STEEL_DARK
			if ratio > 0.65:
				col = PAL_SKY_SLATE if ratio + bayer * 0.25 > 0.72 else PAL_STEEL_MID
			elif ratio > 0.25:
				col = PAL_STEEL_MID if ratio + bayer * 0.25 > 0.35 else PAL_STEEL_DARK
			_set_px(img, x, y, col)

	# Linia dalekiego lasu
	for x in range(w):
		var tree_h := 4 + ((_hash_id("tree_%d" % (x / 3))) % 7)
		for y in range(horizon_y - tree_h, horizon_y):
			_set_px(img, x, y, PAL_OLIVE_DARK)

	# Betonowy mur przejścia granicznego + wieżyczka
	var wall_top := horizon_y - 22
	var wall_w := int(w * 0.62)
	_fill_rect_px(img, 0, wall_top, wall_w, 22, PAL_STEEL_MID)
	_fill_rect_px(img, 0, wall_top, wall_w, 2, PAL_STEEL_LIGHT)
	for px in range(0, wall_w, 12):
		_fill_rect_px(img, px, wall_top + 2, 1, 20, PAL_STEEL_DARK)

	var tx := 10
	_fill_rect_px(img, tx, wall_top - 16, 18, 16, PAL_OLIVE_DARK)
	_fill_rect_px(img, tx - 2, wall_top - 18, 22, 2, PAL_STEEL_LIGHT)
	_fill_rect_px(img, tx + 3, wall_top - 12, 12, 5, PAL_AMBER_GOLD)
	_draw_rect_outline_px(img, tx + 3, wall_top - 12, 12, 5, PAL_BLACK)

	# Asfaltowy plac i przerywana linia pasa
	_fill_rect_px(img, 0, horizon_y, w, h - horizon_y, PAL_STEEL_DARK)
	for x in range(0, w, 10):
		_fill_rect_px(img, x, horizon_y + 8, 5, 2, PAL_PAPER_SHADE)

	# Polski słupek graniczny (biało-czerwony) po prawej
	var post_x := w - 16
	for s in range(5):
		var scol := PAL_WHITE_OFF if s % 2 == 0 else PAL_RED_MUTED
		_fill_rect_px(img, post_x, horizon_y - 20 + s * 4, 5, 4, scol)
	_draw_rect_outline_px(img, post_x, horizon_y - 20, 5, 21, PAL_BLACK)

	# Szlaban biało-czerwony
	var gate_x := int(w * 0.56)
	var gate_y := horizon_y - 10
	_fill_rect_px(img, gate_x - 3, gate_y - 2, 6, 12, PAL_STEEL_LIGHT)
	var bar_len := w - gate_x - 10
	for bx in range(bar_len):
		var bcol := PAL_RED_MUTED if (bx / 6) % 2 == 0 else PAL_WHITE_OFF
		_fill_rect_px(img, gate_x + bx, gate_y, 1, 3, bcol)
		_set_px(img, gate_x + bx, gate_y - 1, PAL_BLACK)
		_set_px(img, gate_x + bx, gate_y + 3, PAL_BLACK)

	# Kolejka małych pikselowych sylwetek w tle
	for q in range(5):
		var qx := 10 + q * 11
		var qy := horizon_y + 3
		var qcol := PAL_BLACK if q % 2 == 0 else PAL_NAVY_COVER
		_fill_rect_px(img, qx - 2, qy - 11, 5, 11, qcol)
		_fill_rect_px(img, qx - 1, qy - 15, 3, 3, PAL_PAPER_SHADE)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_booth_frame_texture(w: int = 160, h: int = 100, lamp_mode: int = 0) -> ImageTexture:
	var key := "booth_frame_%dx%d_%d" % [w, h, lamp_mode]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var ft := 4
	# Ukośne odbicie na szybie
	for y in range(ft, h - ft):
		var gx := ft + int(float(h - y) * 0.25)
		for dx in range(3):
			if gx + dx < w - ft:
				_set_px(img, gx + dx, y, Color(0.85, 0.92, 0.90, 0.08))

	# Stalowa rama szyby kuloodpornej
	_fill_rect_px(img, 0, 0, w, ft, PAL_STEEL_MID)
	_fill_rect_px(img, 0, h - ft, w, ft, PAL_STEEL_MID)
	_fill_rect_px(img, 0, ft, ft, h - ft * 2, PAL_STEEL_MID)
	_fill_rect_px(img, w - ft, ft, ft, h - ft * 2, PAL_STEEL_MID)
	_draw_rect_outline_px(img, 0, 0, w, h, PAL_BLACK)
	_draw_rect_outline_px(img, ft - 1, ft - 1, w - (ft - 1) * 2, h - (ft - 1) * 2, PAL_BLACK)

	# Kratka interkomu na dolnej części szyby
	var gw := 30
	var gh := 10
	var g_x := w / 2 - gw / 2
	var g_y := h - ft - gh - 2
	_fill_rect_px(img, g_x, g_y, gw, gh, PAL_STEEL_DARK)
	_draw_rect_outline_px(img, g_x, g_y, gw, gh, PAL_BLACK)
	for sy in range(g_y + 2, g_y + gh - 2, 3):
		for sx in range(g_x + 3, g_x + gw - 3, 4):
			_fill_rect_px(img, sx, sy, 2, 1, PAL_BLACK)

	# Dwie fizyczne diody LED (Czerwona po lewej, Zielona po prawej)
	var red_on := lamp_mode == 3 or lamp_mode == 4
	var green_on := lamp_mode == 2
	var amber_on := lamp_mode == 1

	_draw_led_px(img, ft + 8, ft + 7, PAL_RED_BRIGHT if red_on else Color(0.30, 0.10, 0.10), red_on)
	_draw_led_px(
		img,
		w - ft - 8,
		ft + 7,
		PAL_GREEN_MUTED.lightened(0.35) if green_on else (PAL_AMBER_GOLD if amber_on else Color(0.10, 0.24, 0.12)),
		green_on or amber_on
	)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_desk_surface_texture(w: int = 180, h: int = 90) -> ImageTexture:
	var key := "desk_surface_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c := PAL_OLIVE_MID if ((x + y) % 4 != 0) else PAL_OLIVE_DARK
			_set_px(img, x, y, c)

	var pad_x := 4
	var pad_y := 4
	var pad_w := w - 8
	var pad_h := h - 10
	_fill_rect_px(img, pad_x, pad_y, pad_w, pad_h, PAL_OLIVE_DARK)
	_draw_rect_outline_px(img, pad_x, pad_y, pad_w, pad_h, PAL_OLIVE_LIGHT)

	var mid_x := pad_x + int(pad_w * 0.56)
	for y in range(pad_y + 3, pad_y + pad_h - 3, 4):
		_fill_rect_px(img, mid_x, y, 1, 2, PAL_OLIVE_LIGHT)

	var ruler_y := h - 5
	_fill_rect_px(img, 4, ruler_y, w - 8, 4, PAL_STEEL_DARK)
	for rx in range(6, w - 6, 4):
		var th := 3 if ((rx - 6) % 20 == 0) else 2
		_fill_rect_px(img, rx, ruler_y, 1, th, PAL_PAPER_SHADE)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_passport_card_texture(country_code: String, w: int = 186, h: int = 114) -> ImageTexture:
	var key := "passport_card_%s_%dx%d" % [country_code, w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var dither := ((x % 4 == 0) and (y % 4 == 0))
			_set_px(img, x, y, PAL_PAPER_SHADE if dither else PAL_PAPER_CREAM)

	var cover_col := PAL_RED_MUTED if country_code == "KRS" else PAL_NAVY_COVER
	_fill_rect_px(img, 2, 2, w - 4, 15, cover_col)
	_fill_rect_px(img, 2, 17, w - 4, 1, PAL_AMBER_GOLD)
	_draw_emblem_px(img, 6, 6, PAL_AMBER_GOLD)

	_draw_rect_outline_px(img, 5, 22, 46, 54, PAL_BLACK)

	_fill_rect_px(img, 3, h - 24, w - 6, 21, PAL_WHITE_OFF)
	_fill_rect_px(img, 3, h - 25, w - 6, 1, PAL_STEEL_MID)

	_draw_rect_outline_px(img, 0, 0, w, h, PAL_BLACK)
	_draw_rect_outline_px(img, 1, 1, w - 2, h - 2, cover_col)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_declaration_card_texture(w: int = 140, h: int = 98) -> ImageTexture:
	var key := "decl_card_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c := Color(0.84, 0.85, 0.77) if ((x + y) % 6 != 0) else PAL_PAPER_SHADE
			_set_px(img, x, y, c)

	_fill_rect_px(img, 2, 2, w - 4, 13, PAL_OLIVE_MID)
	for px in range(4, w - 4, 4):
		_set_px(img, px, 15, PAL_OLIVE_DARK)

	_draw_rect_outline_px(img, 0, 0, w, h, PAL_BLACK)
	_draw_rect_outline_px(img, 1, 1, w - 2, h - 2, PAL_OLIVE_DARK)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_xray_texture(luggage: LuggageScanData) -> ImageTexture:
	## Generuje realistyczny pikselowy podgląd RTG bagażu (140x90 px):
	## organiczne = pomarańcz, elektronika = zieleń, gęsty metal = niebieski/cyjan,
	## kontrabanda = wyraźne modele pistoletu, kartonów papierosów, ostrza lub pakunków.
	var w := 140
	var h := 90
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(XRAY_BG)

	# Siatka kalibracyjna skanera
	for x in range(0, w, 14):
		for y in range(h):
			_set_px(img, x, y, XRAY_GRID)
	for y in range(0, h, 15):
		for x in range(w):
			_set_px(img, x, y, XRAY_GRID)

	# Ramka ekranu RTG
	_draw_rect_outline_px(img, 0, 0, w, h, PAL_OLIVE_LIGHT)

	if luggage == null:
		return ImageTexture.create_from_image(img)

	# Sylwetka walizki z rączką teleskopową i kółkami
	var bx := 14
	var by := 14
	var bw := 112
	var bh := 68

	# Rączka teleskopowa u góry
	_fill_rect_px(img, 54, 4, 32, 3, XRAY_CASE_EDGE)
	_fill_rect_px(img, 54, 7, 3, 7, XRAY_CASE_EDGE)
	_fill_rect_px(img, 83, 7, 3, 7, XRAY_CASE_EDGE)

	# Korpus walizki
	_fill_rect_px(img, bx, by, bw, bh, XRAY_CASE_FILL)
	_draw_rect_outline_px(img, bx, by, bw, bh, XRAY_CASE_EDGE)
	# Narożniki wzmacniające i kółka u dołu
	_fill_rect_px(img, bx, by, 6, 4, XRAY_METAL_BASE)
	_fill_rect_px(img, bx + bw - 6, by, 6, 4, XRAY_METAL_BASE)
	_fill_rect_px(img, bx + 8, by + bh, 8, 4, XRAY_METAL_DARK)
	_fill_rect_px(img, bx + bw - 16, by + bh, 8, 4, XRAY_METAL_DARK)

	var hval := _hash_id(luggage.baggage_tag_id)
	var all_text := (" ".join(luggage.declared_items) + " " + " ".join(luggage.xray_detected_items) + " " + luggage.contraband_description).to_lower()

	# Rysowanie legalnych przedmiotów wg zawartości i deterministycznego układu
	_draw_xray_folded_clothes(img, bx + 6, by + 6)

	if all_text.contains("laptop"):
		_draw_xray_laptop(img, bx + 62, by + 7)
	elif all_text.contains("aparat") or all_text.contains("fotograf"):
		_draw_xray_camera(img, bx + 66, by + 10)
	else:
		_draw_xray_bottle(img, bx + 54, by + 8)
		_draw_xray_boots(img, bx + 72, by + 10)

	if all_text.contains("klucz") or all_text.contains("narzędz"):
		_draw_xray_wrench_and_keys(img, bx + 10, by + 35)
	elif all_text.contains("książ") or all_text.contains("dokument"):
		_draw_xray_book(img, bx + 10, by + 34)
	else:
		_draw_xray_bottle(img, bx + 12, by + 34)

	if (hval % 2) == 0 and not all_text.contains("klucz"):
		_draw_xray_keys(img, bx + 42, by + 38)

	# Kontrabanda: wyraźne modele dopasowane do opisu i typu kontrabandy
	if luggage.contains_contraband:
		var fb_x := bx + 4
		var fb_y := by + bh - 22
		var fb_w := bw - 8
		var fb_h := 19

		# Strefa podwójnego dna / anomalii z przerywaną czerwoną ramką
		_fill_rect_px(img, fb_x, fb_y, fb_w, fb_h, Color(0.18, 0.05, 0.05))
		for rx in range(fb_x, fb_x + fb_w, 4):
			_set_px(img, rx, fb_y, PAL_RED_BRIGHT)
			_set_px(img, rx + 1, fb_y, PAL_RED_BRIGHT)
			_set_px(img, rx, fb_y + fb_h - 1, PAL_RED_BRIGHT)
			_set_px(img, rx + 1, fb_y + fb_h - 1, PAL_RED_BRIGHT)

		if all_text.contains("papieros") or all_text.contains("karton") or luggage.contraband_type == LuggageScanData.ContrabandType.EXCISE_GOODS:
			# Równe kartony papierosów w podwójnym dnie (gęsty pomarańcz)
			_draw_xray_cigarette_cartons(img, fb_x + 4, fb_y + 3)

		if all_text.contains("pistolet") or all_text.contains("broń") or luggage.contraband_type == LuggageScanData.ContrabandType.WEAPONS:
			# Metalowa niebieska sylwetka pistoletu
			_draw_xray_pistol(img, fb_x + 68, fb_y + 2)
		elif all_text.contains("nóż") or all_text.contains("ostrze"):
			_draw_xray_knife(img, fb_x + 64, fb_y + 5)
		elif luggage.contraband_type == LuggageScanData.ContrabandType.NARCOTICS or all_text.contains("pakiety"):
			_draw_xray_contraband_bricks(img, fb_x + 12, fb_y + 3)
		elif luggage.contraband_type != LuggageScanData.ContrabandType.EXCISE_GOODS:
			_draw_xray_contraband_bricks(img, fb_x + 14, fb_y + 3)

	return ImageTexture.create_from_image(img)


static func get_stamp_icon_texture(kind: String) -> ImageTexture:
	var key := "icon14_%s" % kind
	if _cache.has(key):
		return _cache[key]

	var s := 14
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	match kind:
		"NEXT":
			for y in range(3, 11):
				_fill_rect_px(img, 2, 6, 5, 2, PAL_BLACK)
				var span := 5 - absi(y - 7)
				_fill_rect_px(img, 7, y, maxi(1, span), 1, PAL_BLACK)
		"INTERROGATE":
			_draw_rect_outline_px(img, 2, 2, 10, 8, PAL_WHITE_OFF)
			_fill_rect_px(img, 6, 4, 2, 2, PAL_AMBER_GOLD)
			_fill_rect_px(img, 6, 7, 2, 1, PAL_AMBER_GOLD)
		"ACCEPT":
			var pts := [[2, 7], [3, 8], [4, 9], [5, 10], [6, 9], [7, 8], [8, 7], [9, 6], [10, 5], [11, 4]]
			for pt in pts:
				_fill_rect_px(img, pt[0], pt[1], 2, 2, PAL_WHITE_OFF)
		"REJECT":
			for i in range(3, 11):
				_fill_rect_px(img, i, i, 2, 1, PAL_WHITE_OFF)
				_fill_rect_px(img, 13 - i, i, 2, 1, PAL_WHITE_OFF)
		"ALARM":
			for row in range(9):
				var half := 1 + row / 2
				_fill_rect_px(img, 7 - half, 2 + row, half * 2, 1, PAL_AMBER_GOLD)
			_fill_rect_px(img, 6, 5, 2, 3, PAL_BLACK)
			_fill_rect_px(img, 6, 9, 2, 1, PAL_BLACK)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_stamp_bar_texture(w: int = 128, h: int = 72) -> ImageTexture:
	var key := "stamp_bar_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Uchwyt wysuwania po lewej stronie (14 px szerokości)
	var handle_w := 14
	_fill_rect_px(img, 0, 8, handle_w, h - 16, PAL_STEEL_MID)
	_draw_rect_outline_px(img, 0, 8, handle_w, h - 16, PAL_BLACK)
	_fill_rect_px(img, 3, 14, 2, h - 28, PAL_AMBER_GOLD)
	_fill_rect_px(img, 8, 18, 2, h - 36, PAL_STEEL_LIGHT)

	# Główna stalowa belka nośna (górna część wysuwanej listwy)
	var body_x := handle_w - 1
	var body_w := w - body_x
	var beam_h := 22
	_fill_rect_px(img, body_x, 0, body_w, beam_h, PAL_STEEL_MID)
	_fill_rect_px(img, body_x, 0, body_w, 3, PAL_STEEL_LIGHT)
	_fill_rect_px(img, body_x, beam_h - 3, body_w, 3, PAL_STEEL_DARK)
	_draw_rect_outline_px(img, body_x, 0, body_w, beam_h, PAL_BLACK)

	# Boczna prowadnica po prawej
	_fill_rect_px(img, w - 6, beam_h, 6, h - beam_h, PAL_STEEL_DARK)
	_draw_rect_outline_px(img, w - 6, beam_h, 6, h - beam_h, PAL_BLACK)

	# Nity konstrukcyjne
	for rx in [body_x + 5, body_x + body_w / 2, w - 7]:
		_fill_rect_px(img, rx, 4, 2, 2, PAL_STEEL_LIGHT)
		_fill_rect_px(img, rx, beam_h - 6, 2, 2, PAL_BLACK)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_stamp_head_texture(kind: String, pressed: bool = false) -> ImageTexture:
	var key := "stamp_head_%s_%s" % [kind, "down" if pressed else "up"]
	if _cache.has(key):
		return _cache[key]

	var w := 56
	var h := 34
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var is_accept := kind == "ACCEPT"
	var body_col := PAL_GREEN_MUTED if is_accept else PAL_RED_MUTED
	var edge_col := PAL_OLIVE_LIGHT if is_accept else PAL_RED_BRIGHT
	var pad_col := Color(0.11, 0.30, 0.16) if is_accept else Color(0.42, 0.10, 0.10)
	var shift := 5 if pressed else 0

	# Stalowy tłok u góry
	_fill_rect_px(img, 20, 0, 16, 8 + shift, PAL_STEEL_LIGHT)
	_fill_rect_px(img, 23, 0, 10, 8 + shift, PAL_STEEL_MID)
	_draw_rect_outline_px(img, 20, 0, 16, 8 + shift, PAL_BLACK)

	# Korpus stempla
	var head_y := 7 + shift
	var head_h := 16
	_fill_rect_px(img, 4, head_y, w - 8, head_h, body_col)
	_fill_rect_px(img, 4, head_y, w - 8, 3, edge_col)
	_draw_rect_outline_px(img, 4, head_y, w - 8, head_h, PAL_BLACK)

	# Gumowa stopka tuszująca
	_fill_rect_px(img, 2, head_y + head_h, w - 4, 5, pad_col)
	_draw_rect_outline_px(img, 2, head_y + head_h, w - 4, 5, PAL_BLACK)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_ink_stamp_texture(kind: String) -> ImageTexture:
	var key := "ink_stamp_%s" % kind
	if _cache.has(key):
		return _cache[key]

	var w := 82
	var h := 34
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var is_accept := kind == "ACCEPT"
	var ink := Color(0.12, 0.56, 0.24, 0.90) if is_accept else Color(0.76, 0.14, 0.14, 0.90)
	var ink_soft := Color(ink.r, ink.g, ink.b, 0.30)

	for x in range(w):
		for y in range(h):
			var on_outer := x <= 2 or x >= w - 3 or y <= 2 or y >= h - 3
			var on_inner := (x == 5 or x == w - 6 or y == 5 or y == h - 6) and x >= 5 and x <= w - 6 and y >= 5 and y <= h - 6
			if on_outer or on_inner:
				var skip := ((_hash_id("%d_%d" % [x, y])) % 11) == 0
				if not skip:
					_set_px(img, x, y, ink)
			elif x > 5 and x < w - 6 and y > 5 and y < h - 6:
				if ((x + y) % 5) == 0 and ((_hash_id("%d_%d_f" % [x, y])) % 4) == 0:
					_set_px(img, x, y, ink_soft)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_alarm_cover_texture(is_open: bool, w: int = 92, h: int = 28) -> ImageTexture:
	var key := "alarm_cover_%s_%dx%d" % ["open" if is_open else "closed", w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	if is_open:
		_fill_rect_px(img, 0, 0, w, 6, PAL_STEEL_MID)
		_fill_rect_px(img, 2, 1, w - 4, 2, Color(0.76, 0.92, 0.96, 0.65))
		_draw_rect_outline_px(img, 0, 0, w, 6, PAL_BLACK)
		_fill_rect_px(img, 8, 1, 10, 4, PAL_AMBER_GOLD)
		_fill_rect_px(img, w - 18, 1, 10, 4, PAL_AMBER_GOLD)
	else:
		_fill_rect_px(img, 2, 2, w - 4, h - 4, Color(0.68, 0.88, 0.94, 0.30))
		for y in range(3, h - 3):
			var gx := 8 + (h - y)
			for dx in range(4):
				_set_px(img, gx + dx, y, Color(0.95, 0.98, 1.0, 0.55))
				_set_px(img, gx + 18 + dx, y, Color(0.95, 0.98, 1.0, 0.35))

		for x in range(w):
			var stripe := ((x / 6) % 2) == 0
			var c := PAL_AMBER_GOLD if stripe else PAL_BLACK
			_set_px(img, x, 0, c)
			_set_px(img, x, 1, c)
			_set_px(img, x, h - 2, c)
			_set_px(img, x, h - 1, c)
		for y in range(h):
			var stripe_y := ((y / 6) % 2) == 0
			var cy := PAL_AMBER_GOLD if stripe_y else PAL_BLACK
			_set_px(img, 0, y, cy)
			_set_px(img, 1, y, cy)
			_set_px(img, w - 2, y, cy)
			_set_px(img, w - 1, y, cy)
		_fill_rect_px(img, w / 2 - 10, h - 4, 20, 3, PAL_STEEL_LIGHT)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_shutter_texture(w: int = 160, h: int = 100) -> ImageTexture:
	var key := "shutter_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var slat_pos := y % 8
		var col := PAL_STEEL_MID
		if slat_pos == 0:
			col = PAL_BLACK
		elif slat_pos == 1 or slat_pos == 2:
			col = PAL_STEEL_LIGHT
		elif slat_pos >= 6:
			col = PAL_STEEL_DARK
		for x in range(w):
			_set_px(img, x, y, col)

	_fill_rect_px(img, 0, 0, 4, h, PAL_STEEL_DARK)
	_fill_rect_px(img, w - 4, 0, 4, h, PAL_STEEL_DARK)
	_draw_rect_outline_px(img, 0, 0, w, h, PAL_BLACK)

	_fill_rect_px(img, 4, h - 8, w - 8, 6, PAL_STEEL_DARK)
	_fill_rect_px(img, w / 2 - 18, h - 6, 36, 3, PAL_AMBER_GOLD)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_bribe_envelope_texture(w: int = 120, h: int = 72) -> ImageTexture:
	var key := "bribe_env_%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Wystający plik banknotów z koperty (zieleń + złote paski)
	var bill_base := PAL_GREEN_MUTED
	var bill_light := Color(0.32, 0.68, 0.38)
	for b in range(3):
		var bx := 18 + b * 6
		var by := 4 + b * 2
		_fill_rect_px(img, bx, by, 72, 26, bill_base)
		_draw_rect_outline_px(img, bx, by, 72, 26, PAL_BLACK)
		_fill_rect_px(img, bx + 4, by + 4, 18, 12, bill_light)
		_fill_rect_px(img, bx + 32, by + 2, 10, 20, PAL_AMBER_GOLD)

	# Korpus szarej/kremowej koperty
	var env_y := 18
	var env_h := h - env_y - 2
	_fill_rect_px(img, 6, env_y, w - 12, env_h, PAL_PAPER_SHADE)
	_fill_rect_px(img, 8, env_y + 2, w - 16, env_h - 4, PAL_PAPER_CREAM)
	_draw_rect_outline_px(img, 6, env_y, w - 12, env_h, PAL_BLACK)

	# Czerwona pieczęć / taśma na kopercie
	_fill_rect_px(img, w / 2 - 14, env_y + 10, 28, 10, PAL_RED_MUTED)
	_draw_rect_outline_px(img, w / 2 - 14, env_y + 10, 28, 10, PAL_BLACK)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


# --- Modele przedmiotów RTG ---

static func _draw_xray_folded_clothes(img: Image, x: int, y: int) -> void:
	_fill_rect_px(img, x, y, 36, 20, XRAY_ORG_BASE)
	_draw_rect_outline_px(img, x, y, 36, 20, XRAY_ORG_LIGHT)
	_fill_rect_px(img, x + 2, y + 6, 32, 2, XRAY_ORG_DARK)
	_fill_rect_px(img, x + 2, y + 12, 32, 2, XRAY_ORG_DARK)
	# Guziki koszuli (drobny detal)
	_fill_rect_px(img, x + 17, y + 3, 2, 2, XRAY_ORG_LIGHT)
	_fill_rect_px(img, x + 17, y + 9, 2, 2, XRAY_ORG_LIGHT)
	_fill_rect_px(img, x + 17, y + 15, 2, 2, XRAY_ORG_LIGHT)


static func _draw_xray_laptop(img: Image, x: int, y: int) -> void:
	_fill_rect_px(img, x, y, 38, 26, XRAY_ELEC_BASE)
	_draw_rect_outline_px(img, x, y, 38, 26, XRAY_ELEC_LIGHT)
	# Płyta główna i bateria wewnątrz
	_fill_rect_px(img, x + 3, y + 3, 18, 12, XRAY_ELEC_DARK)
	_fill_rect_px(img, x + 24, y + 4, 10, 8, XRAY_METAL_BASE)
	_fill_rect_px(img, x + 5, y + 18, 28, 4, XRAY_METAL_LIGHT)


static func _draw_xray_camera(img: Image, x: int, y: int) -> void:
	_fill_rect_px(img, x, y + 4, 28, 18, XRAY_ELEC_BASE)
	_draw_rect_outline_px(img, x, y + 4, 28, 18, XRAY_ELEC_LIGHT)
	_fill_rect_px(img, x + 8, y, 12, 4, XRAY_ELEC_DARK)
	# Obiektyw (gęstszy metal/szkło)
	_draw_circle_outline_px(img, x + 14, y + 13, 6, XRAY_METAL_LIGHT)
	_fill_rect_px(img, x + 11, y + 10, 6, 6, XRAY_METAL_BASE)


static func _draw_xray_boots(img: Image, x: int, y: int) -> void:
	# Sylwetka buta
	_fill_rect_px(img, x, y, 12, 16, XRAY_ORG_DARK)
	_fill_rect_px(img, x, y + 10, 22, 8, XRAY_ORG_BASE)
	_draw_rect_outline_px(img, x, y + 10, 22, 8, XRAY_ORG_LIGHT)


static func _draw_xray_bottle(img: Image, x: int, y: int) -> void:
	_fill_rect_px(img, x + 3, y, 4, 4, XRAY_ELEC_LIGHT)
	_fill_rect_px(img, x, y + 4, 10, 16, XRAY_ORG_BASE)
	_draw_rect_outline_px(img, x, y + 4, 10, 16, XRAY_ORG_LIGHT)
	_fill_rect_px(img, x + 2, y + 9, 6, 9, XRAY_ORG_DARK)


static func _draw_xray_book(img: Image, x: int, y: int) -> void:
	_fill_rect_px(img, x, y, 22, 16, XRAY_ORG_BASE)
	_draw_rect_outline_px(img, x, y, 22, 16, XRAY_ORG_LIGHT)
	_fill_rect_px(img, x + 3, y + 2, 2, 12, XRAY_ORG_DARK)


static func _draw_xray_keys(img: Image, x: int, y: int) -> void:
	_draw_rect_outline_px(img, x, y, 6, 6, XRAY_METAL_LIGHT)
	_fill_rect_px(img, x + 6, y + 2, 10, 2, XRAY_METAL_BASE)
	_fill_rect_px(img, x + 11, y + 4, 2, 3, XRAY_METAL_LIGHT)
	_fill_rect_px(img, x + 14, y + 4, 2, 2, XRAY_METAL_LIGHT)


static func _draw_xray_wrench_and_keys(img: Image, x: int, y: int) -> void:
	# Klucz płaski (niebieski metal)
	_fill_rect_px(img, x, y + 4, 26, 4, XRAY_METAL_BASE)
	_fill_rect_px(img, x + 2, y + 2, 6, 8, XRAY_METAL_LIGHT)
	_fill_rect_px(img, x + 2, y + 5, 3, 2, XRAY_CASE_FILL)
	_fill_rect_px(img, x + 22, y + 2, 6, 8, XRAY_METAL_LIGHT)
	_fill_rect_px(img, x + 25, y + 5, 3, 2, XRAY_CASE_FILL)
	_draw_xray_keys(img, x + 36, y + 2)


static func _draw_xray_cigarette_cartons(img: Image, x: int, y: int) -> void:
	# 3 kartony po 2 rzędy w podwójnym dnie
	for c in range(3):
		var cx := x + c * 20
		_fill_rect_px(img, cx, y, 17, 13, XRAY_ORG_DARK)
		_draw_rect_outline_px(img, cx, y, 17, 13, XRAY_ORG_LIGHT)
		_fill_rect_px(img, cx + 2, y + 6, 13, 1, XRAY_ORG_BASE)
		for p in range(cx + 3, cx + 15, 3):
			_fill_rect_px(img, p, y + 2, 1, 3, XRAY_ORG_LIGHT)
			_fill_rect_px(img, p, y + 8, 1, 3, XRAY_ORG_LIGHT)


static func _draw_xray_pistol(img: Image, x: int, y: int) -> void:
	# Wyraźna niebieska metalowa sylwetka pistoletu (lufa, zamek, spust, rękojeść)
	# Zamek / lufa
	_fill_rect_px(img, x, y + 1, 26, 5, XRAY_METAL_BASE)
	_draw_rect_outline_px(img, x, y + 1, 26, 5, XRAY_METAL_LIGHT)
	# Muszka
	_fill_rect_px(img, x + 23, y, 2, 1, XRAY_METAL_LIGHT)
	# Rękojeść pod kątem
	_fill_rect_px(img, x + 1, y + 6, 7, 9, XRAY_METAL_DARK)
	_draw_rect_outline_px(img, x + 1, y + 6, 7, 9, XRAY_METAL_LIGHT)
	# Kabłąk spustu i spust
	_draw_rect_outline_px(img, x + 8, y + 6, 6, 4, XRAY_METAL_LIGHT)
	_set_px(img, x + 10, y + 7, XRAY_METAL_BASE)


static func _draw_xray_knife(img: Image, x: int, y: int) -> void:
	# Rękojeść + ostre niebieskie ostrze
	_fill_rect_px(img, x, y + 3, 10, 4, XRAY_ORG_DARK)
	_fill_rect_px(img, x + 10, y + 1, 2, 8, XRAY_METAL_LIGHT)
	for i in range(18):
		var h := maxi(1, 5 - i / 4)
		_fill_rect_px(img, x + 12 + i, y + 3, 1, h, XRAY_METAL_BASE)
		_set_px(img, x + 12 + i, y + 3, XRAY_METAL_LIGHT)


static func _draw_xray_contraband_bricks(img: Image, x: int, y: int) -> void:
	for b in range(3):
		var bx := x + b * 24
		_fill_rect_px(img, bx, y, 20, 12, XRAY_ORG_DARK)
		_draw_rect_outline_px(img, bx, y, 20, 12, XRAY_ORG_LIGHT)
		_fill_rect_px(img, bx + 8, y, 4, 12, PAL_RED_BRIGHT)


# --- Prymitywy pikselowe ---

static func _apply_bayer_monochrome_dither(img: Image, w: int, h: int) -> void:
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var threshold := _bayer2x2(x, y)
			var quantized: Color
			if luma + threshold * 0.18 > 0.72:
				quantized = PAL_PAPER_CREAM
			elif luma + threshold * 0.18 > 0.45:
				quantized = PAL_PAPER_SHADE
			elif luma + threshold * 0.18 > 0.24:
				quantized = PAL_STEEL_MID
			else:
				quantized = PAL_BLACK
			img.set_pixel(x, y, quantized)


static func _bayer2x2(x: int, y: int) -> float:
	var idx := (x & 1) + ((y & 1) << 1)
	match idx:
		0: return 0.0
		1: return 0.5
		2: return 0.75
		3: return 0.25
	return 0.0


static func _draw_led_px(img: Image, cx: int, cy: int, color: Color, glow: bool) -> void:
	if glow:
		_fill_rect_px(img, cx - 2, cy - 2, 5, 5, Color(color.r, color.g, color.b, 0.35))
	_draw_rect_outline_px(img, cx - 2, cy - 2, 5, 5, PAL_BLACK)
	_fill_rect_px(img, cx - 1, cy - 1, 3, 3, color)


static func _draw_emblem_px(img: Image, ox: int, oy: int, col: Color) -> void:
	_fill_rect_px(img, ox + 3, oy, 1, 7, col)
	_fill_rect_px(img, ox, oy + 3, 7, 1, col)
	_fill_rect_px(img, ox + 2, oy + 2, 3, 3, col)


static func _set_px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


static func _fill_rect_px(img: Image, x: int, y: int, rw: int, rh: int, col: Color) -> void:
	for py in range(y, y + rh):
		for px in range(x, x + rw):
			_set_px(img, px, py, col)


static func _draw_rect_outline_px(img: Image, x: int, y: int, rw: int, rh: int, col: Color) -> void:
	_fill_rect_px(img, x, y, rw, 1, col)
	_fill_rect_px(img, x, y + rh - 1, rw, 1, col)
	_fill_rect_px(img, x, y, 1, rh, col)
	_fill_rect_px(img, x + rw - 1, y, 1, rh, col)


static func _fill_ellipse_px(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var x0 := int(floorf(cx - rx))
	var x1 := int(ceilf(cx + rx))
	var y0 := int(floorf(cy - ry))
	var y1 := int(ceilf(cy + ry))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_set_px(img, x, y, col)


static func _draw_circle_outline_px(img: Image, cx: int, cy: int, radius: int, col: Color) -> void:
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			var d2 := (x - cx) * (x - cx) + (y - cy) * (y - cy)
			if d2 >= (radius - 1) * (radius - 1) and d2 <= radius * radius:
				_set_px(img, x, y, col)


static func _hash_id(value: String) -> int:
	var acc := 2166136261
	for i in range(value.length()):
		acc = int((acc ^ value.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return acc
