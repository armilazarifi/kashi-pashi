extends Control

const FONT = preload("res://assets/fonts/KashiArabic-Regular.ttf")
const FLORAL = preload("res://assets/images/background_floral.png")
const CYPRESS = preload("res://assets/images/background_cypress.png")
const FLOWER = preload("res://assets/images/medallion_flower.png")
const DIAMOND = preload("res://assets/images/medallion_diamond.png")
const CORNER = preload("res://assets/images/corner_ornament.png")
const NEXT = preload("res://ui/persian_navigation/next_button.tscn")
const PREVIOUS = preload("res://ui/persian_navigation/previous_button.tscn")
const TEAL = Color("#214f51")
const GOLD = Color("#B59B5D")
const PAPER = Color("#FBF8EF")

func digits(value: int) -> String:
	var result := ""
	for c in str(value):
		result += "۰۱۲۳۴۵۶۷۸۹"[int(c)]
	return result

func art(key: String, state: String) -> Texture2D:
	return load("res://assets/mosaics/%s/%s.png" % [key, state])

func fit(extent: Vector2, area: Rect2) -> Rect2:
	var scaled := extent * minf(area.size.x / extent.x, area.size.y / extent.y)
	return Rect2(area.get_center() - scaled / 2.0, scaled)

func picture(tex: Texture2D, area: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	var box := fit(tex.get_size(), area)
	sprite.centered = false
	sprite.texture = tex
	sprite.position = box.position
	sprite.scale = box.size / tex.get_size()
	add_child(sprite)
	return sprite

func words(value: String, area: Rect2, pixels: int, ink := TEAL) -> Label:
	var item := Label.new()
	item.language = "fa"
	item.text_direction = Control.TEXT_DIRECTION_RTL
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var face := FontVariation.new()
	face.base_font = FONT
	face.spacing_top = -roundi(pixels * 0.50)
	face.spacing_bottom = -roundi(pixels * 0.50)
	item.add_theme_font_override("font", face)
	item.add_theme_font_size_override("font_size", pixels)
	item.add_theme_color_override("font_color", ink)
	item.add_theme_constant_override("line_spacing", -4)
	item.text = value
	item.position = area.position
	item.size = area.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(item)
	return item

func action(value: String, area: Rect2, callback: Callable, clear := false) -> Button:
	var button := Button.new()
	button.text = value
	button.language = "fa"
	button.text_direction = Control.TEXT_DIRECTION_RTL
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 23)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT if clear else PAPER
		style.border_color = GOLD if state == "normal" else TEAL
		style.set_border_width_all(2 if state == "normal" else 4)
		style.set_corner_radius_all(3 if clear else 10)
		button.add_theme_stylebox_override(state, style)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color, TEAL)
	button.position = area.position
	button.size = area.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	add_child(button)
	return button

# Both screens are already laid out when the crossfade starts.
func crossfade(outgoing: Control, incoming: Control) -> Tween:
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	incoming.modulate.a = 0.0
	incoming.pivot_offset = Vector2(360,640)
	outgoing.pivot_offset = incoming.pivot_offset
	incoming.scale = Vector2.ONE * 0.989
	motion.tween_property(incoming, "modulate:a", 1.0, 0.42)
	motion.tween_property(incoming, "scale", Vector2.ONE, 0.42)
	motion.tween_property(outgoing, "modulate:a", 0.0, 0.42)
	motion.tween_property(outgoing, "scale", Vector2.ONE * 1.009, 0.42)
	return motion

# The board sprite defines the original pixel space at every preview scale.
func mount_target(surface: Sprite2D, tile: Dictionary) -> void:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = tile.texture
	sprite.position = tile.box.position
	surface.add_child(sprite)

func mosaic_preview(key: String, data: Dictionary, area: Rect2) -> Sprite2D:
	var done: bool = data.remaining.is_empty()
	var surface := picture(art(key, "complete" if done else "board"), area)
	if not done:
		for target in data.occupied:
			mount_target(surface, data.rows[target])
	return surface

func caption(text_value: String, x: float, y: float, width: float, pixels: int, weight := 0.0) -> Label:
	var label := words(text_value, Rect2(x-width/2, y-pixels, width, pixels*2), pixels)
	var face := label.get_theme_font("font") as FontVariation
	face.variation_embolden = weight
	if pixels >= 55:
		face.spacing_top = -roundi(pixels * 0.79)
		face.spacing_bottom = face.spacing_top
		label.size.y = pixels * 1.11
		label.position.y = y - label.size.y/2
	return label

func slab(box: Rect2, fill: Color, radius: int, border := Color.TRANSPARENT, depth := 0) -> Panel:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	if border.a > 0:
		style.border_color = border
		style.set_border_width_all(2)
	if depth:
		style.shadow_size = depth
		style.shadow_offset = Vector2(0,3)
		style.shadow_color = Color("#633b1730")
	panel.add_theme_stylebox_override("panel",style)
	panel.position = box.position
	panel.size = box.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel

func backdrop(tex: Texture2D, opacity: float) -> void:
	var bg := Sprite2D.new()
	bg.texture = tex
	bg.position = Vector2(360,640)
	var factor := 1280.0 / tex.get_height()
	bg.scale = Vector2.ONE * factor
	bg.region_enabled = true
	var portion := Vector2(720,1280) / factor
	bg.region_rect = Rect2((tex.get_size()-portion)/2,portion)
	bg.modulate.a = opacity
	add_child(bg)

func corners(top: int, bottom: int, margin: int) -> void:
	for low in [false,true]:
		for right in [false,true]:
			var side := bottom if low else top
			var art_box := Rect2(720-margin-side if right else margin,1280-margin-side if low else margin,side,side)
			var ornament := picture(CORNER, art_box)
			ornament.flip_h = right
			ornament.flip_v = low

func divider(y: float, length: float, size_px := 28.0, flower := false) -> void:
	if length > 0:
		for pos in [360-length-size_px/2-5,360+size_px/2+5]:
			slab(Rect2(pos,y,length,1),GOLD,0)
	picture(FLOWER if flower else DIAMOND,Rect2(360-size_px/2,y-size_px/2,size_px,size_px))

func hotspot(box: Rect2, callback: Callable, roundness := 8) -> Button:
	var hit := Button.new()
	hit.size = box.size
	hit.position = box.position
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT
		style.set_corner_radius_all(roundness)
		if state == "hover":
			style.bg_color = Color("#fff5bb32")
		elif state in ["pressed","hover_pressed"]:
			style.bg_color = Color("#8e6f392a")
		elif state == "focus":
			style.set_border_width_all(1)
			style.border_color = Color("#c49e5e95")
		hit.add_theme_stylebox_override(state,style)
	hit.focus_mode = Control.FOCUS_NONE
	hit.pressed.connect(callback)
	add_child(hit)
	return hit

func arrow(next: bool, center: Vector2, side: float, callback: Callable) -> TextureButton:
	var b: TextureButton = (NEXT if next else PREVIOUS).instantiate()
	b.layout_direction = Control.LAYOUT_DIRECTION_LTR
	b.tooltip_text = ""
	b.custom_minimum_size = Vector2.ZERO
	b.size = Vector2.ONE * side
	b.position = center - b.size/2
	b.pressed.connect(callback)
	add_child(b)
	return b

func navigation(center: Vector2, side: float, text_value: String, callback: Callable) -> TextureButton:
	var b := arrow(false,center,side,callback)
	caption(text_value,center.x,center.y+side*0.76,94,roundi(side*0.32))
	hotspot(Rect2(center.x-40,center.y+side/2,80,side*0.54),callback)
	return b

func radiance(area: Rect2, core: Color) -> Sprite2D:
	var glow := GradientTexture2D.new()
	glow.width = 192
	glow.height = 192
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5,0.5)
	glow.fill_to = Vector2(1,0.5)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([core,Color("#ffce6200")])
	return picture(glow,area)
