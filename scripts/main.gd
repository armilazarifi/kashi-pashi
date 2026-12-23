extends "res://scripts/ui_base.gd"

const PUZZLE = preload("res://scenes/Puzzle.tscn")
const MAP = preload("res://assets/images/iran_map.png")
const PAVILION = preload("res://assets/images/hafezieh_pavilion.png")
const DialogCard = preload("res://scripts/dialog_card.gd")
var presentation
var landmark: Sprite2D
var arrival := 0.0
const THEME = preload("res://assets/audio/theme.wav")
const MUSIC_DB := -15.0
var music := AudioStreamPlayer.new()
var music_fade: Tween
var listening := false
var on_map := true
var session = preload("res://scripts/session.gd").new()
var workspace
var location: Control
var switching := false

static func fitted_size(usable: Vector2i) -> Vector2i:
	# Whole 9:16 units leave room for borders and the title bar.
	var units := mini(72, mini(floori((usable.x - 32) / 9.0), floori((usable.y - 64) / 16.0)))
	return Vector2i(9, 16) * maxi(1, units)

func _ready() -> void:
	if DisplayServer.get_name() != "headless" and OS.has_feature("pc"):
		var window := get_window()
		var area := DisplayServer.screen_get_usable_rect(window.current_screen)
		if window.mode == Window.MODE_WINDOWED and area.size.x >= 41 and area.size.y >= 80:
			window.size = fitted_size(area.size)
			window.position = area.position + (area.size - window.size) / 2
	location = build_location(true)
	var track := THEME as AudioStreamWAV
	track.loop_begin = 0
	track.loop_end = roundi(track.get_length() * track.mix_rate)
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	add_child(music)
	music.stream = track
	music.volume_db = -40.0
	music.play()
	fade_music(MUSIC_DB,0.19)

func fade_music(level: float, seconds: float) -> void:
	if music_fade:
		music_fade.kill()
	music_fade = music.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	music_fade.tween_property(music,"volume_db",level,seconds)

func mentor_music(active: bool) -> void:
	if listening == active:
		return
	listening = active
	fade_music(MUSIC_DB - 6.0 if active else MUSIC_DB,0.5 if active else 0.85)

func build_location(map_page: bool) -> Control:
	var layer := Control.new()
	layer.size = Vector2(720,1280)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	var start := get_child_count()
	if map_page:
		backdrop(FLORAL,0.54)
		var illustration := picture(MAP,Rect2(0,294,720,720))
		var material_map := ShaderMaterial.new()
		material_map.shader = preload("res://scripts/map_edge.gdshader")
		illustration.material = material_map
		corners(92,70,12)
		var logo := caption("کاشی پاشی",360,145,660,74,0.58)
		var glaze := ShaderMaterial.new()
		glaze.shader = preload("res://scripts/glaze.gdshader")
		logo.material = glaze
		logo.add_theme_color_override("font_shadow_color",Color("#124848"))
		logo.add_theme_constant_override("shadow_offset_y",3)
		logo.add_theme_constant_override("shadow_offset_x",0)
		caption("راز هر نقش در پیوندهاست.",360,216,620,28)
		divider(264,107)
		divider(1101,109,57,true)
		landmark = radiance(Rect2(241,706,132,132),Color("#fff292"))
		landmark.modulate.a = 0
		hotspot(Rect2(265,731,84,82),visit.bind(false),26)
	else:
		backdrop(CYPRESS,0.78)
		corners(69,69,16)
		caption("حافظیه",360,106,420,62,0.72)
		caption("شیراز",360,171,300,26)
		navigation(Vector2(651,129),60,"نقشه",visit.bind(true))
		divider(215,113)
		picture(PAVILION,Rect2(13,233,694,521))
		divider(770,76)
		caption("نقش‌ها",360,814,400,33,0.45)
		panel("square",Rect2(420,864,230,230),"راز تقارن")
		panel("band",Rect2(34,920,306,118),"شکوه تکرار")
		if session.count_done() == session.boards.size():
			slab(Rect2(262,1191,196,53),Color("#e6d3ad"),9)
			caption("شروع دوباره",360,1216,184,21)
			hotspot(Rect2(262,1191,196,53),restart)
		else:
			divider(1227,0,44,true)
	while get_child_count() > start:
		get_child(start).reparent(layer,false)
	on_map = map_page
	return layer

func panel(key: String, box: Rect2, title: String) -> void:
	slab(box,Color("#e6cf9d"),2,Color.TRANSPARENT,6)
	mosaic_preview(key,session.boards[key],box)
	caption(title,box.get_center().x,1130,320,28,0.42)
	hotspot(box.grow(5),open_puzzle.bind(key))

func visit(map_page: bool) -> void:
	if presentation or switching or workspace != null or on_map == map_page:
		return
	if on_map:
		session.welcomed = true
		landmark.hide()
	switching = true
	var previous := location
	arrival = 0
	location = build_location(map_page)
	await crossfade(previous,location).finished
	remove_child(previous)
	previous.queue_free()
	switching = false

func show_hafezieh() -> void:
	if location != null:
		remove_child(location)
		location.queue_free()
	arrival = 0
	location = build_location(false)

func _input(_event: InputEvent) -> void:
	if switching or (on_map and not session.welcomed and not presentation):
		get_viewport().set_input_as_handled()

func restart() -> void:
	if presentation or switching or workspace != null:
		return
	session.reset()
	show_hafezieh()

func open_puzzle(key: String) -> void:
	if presentation or on_map or switching or workspace != null:
		return
	switching = true
	workspace = PUZZLE.instantiate()
	workspace.session = session
	workspace.key = key
	workspace.leave.connect(return_home, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	add_child(workspace)
	await crossfade(location, workspace).finished
	location.hide()
	workspace.locked = false
	switching = false

func return_home() -> void:
	if presentation or switching or workspace == null:
		return
	switching = true
	show_hafezieh()
	await crossfade(workspace, location).finished
	remove_child(workspace)
	workspace.queue_free()
	workspace = null
	switching = false

func _process(delta: float) -> void:
	var card = workspace.presentation if workspace else presentation
	if card and card.portrait and not listening and not card.has_meta("music_connected"):
		card.set_meta("music_connected",true)
		mentor_music(true)
		card.dismissing.connect(mentor_music.bind(false),CONNECT_ONE_SHOT)
	elif listening and not card:
		mentor_music(false)
	if switching or workspace or presentation:
		return
	if on_map and not session.welcomed:
		arrival += delta
		if arrival >= 1.0:
			show_story(1)
	elif not on_map and not session.concluded and session.count_done()==2:
		arrival += delta
		if arrival >= 1.1:
			show_story(6)

func show_story(id: int) -> void:
	presentation = DialogCard.new()
	add_child(presentation)
	presentation.present(id)
	await presentation.dismissed
	presentation = null
	if id == 1:
		session.welcomed = true
		var pulse := location.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		for i in 2:
			if i:
				pulse.tween_interval(6.0)
			pulse.tween_property(landmark,"modulate:a",0.77,0.9)
			pulse.tween_property(landmark,"modulate:a",0.0,1.1)
	else:
		session.concluded = true

func _exit_tree() -> void:
	music.stop()
	music.stream = null
	# The headless audio driver processes queued stops on its own clock.
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(240)
