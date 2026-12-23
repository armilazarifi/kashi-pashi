extends "res://scripts/ui_base.gd"

signal dismissing
signal dismissed
const MENTOR = preload("res://assets/images/mentor.webp")
const STONE = preload("res://assets/images/turquoise_stone.png")
const TEXT := [
	"",
	"فرزندم، به دنیای کاشی‌کاری ایران خوش آمدی! در دل نقش‌های زیبای ایرانی، رازهایی پنهان شده‌اند. آماده‌ای آن‌ها را کشف کنیم؟ بیا از حافظیه شروع کنیم.",
	"فرزندم، این نقش رازی دارد. به دو طرف آن خوب نگاه کن. فکر می‌کنی چه ارتباطی با هم دارند؟",
	"آفرین فرزندم! دیدی که دو طرف نقش مثل تصویر یکدیگر در آینه هستند؟ این یعنی تقارن آینه‌ای.",
	"فرزندم، این نقش شاید پیچیده به نظر برسد، اما راز ساده‌ای دارد. می‌توانی بخشی را پیدا کنی که تکرار شده است؟",
	"آفرین فرزندم! دیدی که چطور با تکرار یک بخش کوچک، نقشی بزرگ ساخته می‌شود؟ به کوچک‌ترین بخشی که تکرار می‌شود، واحد تکرار می‌گوییم.",
	"آفرین فرزندم! امروز یاد گرفتی که تقارن به نقش‌ها نظم می‌دهد و تکرار، از شکل‌های کوچک نقش‌های بزرگ می‌سازد. حالا تو هم دو راز هنر کاشی‌کاران ایرانی را می‌دانی: تقارن و تکرار.",
	"آفرین! آسمان تکه‌ای از آبی خودش را به شکل یک فیروزه به تو بخشید."
]
var event_id: int
var next: Button
var message: Label
var portrait: Sprite2D
var stone: Sprite2D
var content := Node2D.new()
var busy := true

func present(id: int, hint := "", completed_square := false, completed_band := false) -> void:
	event_id = id
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	size = Vector2(720,1280)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var teaching := id in [3,5]
	if id != 0:
		var veil := ColorRect.new()
		veil.size = size
		var blur := ShaderMaterial.new()
		blur.shader = preload("res://scripts/veil.gdshader")
		blur.set_shader_parameter("teaching",teaching)
		veil.material = blur
		add_child(veil)
	add_child(content)
	var box := Rect2()
	if id == 6:
		box = Rect2(24,383,410,514)
	elif id in [2,3,4]:
		box = Rect2(24,466,410,348)
	elif id in [1,5]:
		box = Rect2(24,440,410,400)
	if teaching:
		box.position.y = (883 if completed_square else 765) if id == 3 else 695 if completed_band else 573
	if id == 0:
		box = Rect2(67,883 if completed_square else 754,586,226)
	elif id == 7:
		box = Rect2(64,797,592,244)
		var halo := radiance(Rect2(112,365,496,496),Color("#fff3a5"))
		halo.reparent(content,false)
		var shimmer := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		shimmer.tween_property(halo,"modulate:a",0.58,1.65)
		shimmer.tween_property(halo,"modulate:a",1.0,1.65)
		stone = picture(STONE,Rect2(206,468,308,308))
		stone.centered = true
		stone.position = Vector2(360,622)
		stone.reparent(content,false)
		var target := stone.scale
		stone.scale *= 0.87
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(stone,"scale",target,0.88)
	else:
		# Crop the blank side margins through sprite region only.
		portrait = Sprite2D.new()
		portrait.texture = MENTOR
		portrait.region_enabled = true
		portrait.region_rect = Rect2(190,0,890,883)
		portrait.scale = Vector2.ONE*0.389
		portrait.position = Vector2(541,box.get_center().y+2)
		var matte := ShaderMaterial.new()
		matte.shader = preload("res://scripts/portrait.gdshader")
		portrait.material = matte
		content.add_child(portrait)
	var cream := Color("#fff3d9")
	slab(box,cream,24,GOLD,9).reparent(content,false)
	if portrait:
		var tip := Polygon2D.new()
		tip.polygon = PackedVector2Array([Vector2(-4,-18),Vector2(32,-9),Vector2(-4,15)])
		tip.position = Vector2(box.end.x,box.get_center().y-63)
		tip.color = cream
		content.add_child(tip)
	var area := box.grow_individual(-22,-13,-22,-89)
	message = words(hint if id==0 else TEXT[id],area,23 if id else 22)
	var face := message.get_theme_font("font") as FontVariation
	face.spacing_top = -6
	face.spacing_bottom = -6
	message.add_theme_constant_override("line_spacing",2)
	message.reparent(content,false)
	message.size = area.size
	var button_box := Rect2(box.get_center().x-90,box.end.y-78,180,58)
	next = action("ادامه" if id else "بستن",button_box,dismiss)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#317578") if state=="hover" else Color("#205458") if "pressed" in state else Color("#28666a")
		style.set_corner_radius_all(12)
		next.add_theme_stylebox_override(state,style)
		next.add_theme_color_override("font_"+state+"_color",PAPER)
	next.add_theme_color_override("font_color",PAPER)
	next.reparent(content,false)
	next.disabled = true
	modulate.a = 0
	content.position.y = 13
	transition(1.0,0,0.88 if id==7 else 0.48 if id else 0.2).finished.connect(enable_continue)

func enable_continue() -> void:
	busy = false
	next.disabled = false
	next.grab_focus()

func transition(alpha: float, offset: float, duration: float) -> Tween:
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self,"modulate:a",alpha,duration)
	t.tween_property(content,"position:y",offset,duration)
	return t

func dismiss() -> void:
	if busy:
		return
	busy = true
	next.disabled = true
	dismissing.emit()
	await transition(0,10,0.46 if event_id else 0.18).finished
	hide()
	dismissed.emit()
	queue_free()
