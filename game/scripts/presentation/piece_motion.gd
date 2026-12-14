extends Node2D
## Draw on the portrait's local canvas. The layout and the aiming reticle still use
## the unanimated portrait rectangle, including in the two travelling overlays.
const COURIER = preload("res://assets/atlas/combat.png")
const POSES := [Rect2(0,0,625,598), Rect2(645,0,615,600), Rect2(0,635,621,609), Rect2(636,630,624,614)]
const INK := Color("071626b8")
var portrait: TextureRect
var hero: bool
var selected: bool
var enemy: bool
var action: StringName
var effect: Node
var elapsed := 0.0
var phase := 0.0
var pose: int:
	get:
		if is_processing() and action == &"Attacker":
			var timing: float = effect.elapsed - effect.contact_time
			return 2 if timing < -0.068 else 3 if timing < 0.145 else 1
		if is_processing() and action == &"Mover":
			return 0 if effect.landed else 1
		if is_processing() and action == &"Defender" and effect.contacted:
			return 2
		return 1 if selected else 0

static func courier_pose(index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = COURIER
	texture.region = POSES[index]
	texture.filter_clip = true
	return texture

func setup(image: TextureRect, tile: Control, unit: Dictionary, active: bool, reduced: bool) -> void:
	name = "PieceMotion"
	portrait = image
	portrait.add_child(self)
	portrait.self_modulate.a = 0.0
	portrait.resized.connect(queue_redraw)
	hero = unit.get("portrait","") == "hero"
	enemy = unit.side != 0
	selected = active
	if hero:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tile.name in [&"Attacker", &"Defender", &"Mover"]:
		effect = tile.get_parent()
		action = tile.name
	phase = 0.0 if reduced else fposmod(float(unit.get("uid", 0)) * 2.4, TAU)
	set_process(not reduced)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	var bounds := portrait.size
	if bounds.x <= 1 or bounds.y <= 1 or portrait.texture == null:
		return
	var glow := Color("ff9d55") if enemy else Color("64ebde")
	if selected:
		glow = Color("ffdc77")
	var wave := sin(elapsed * 2.8 + phase)
	var diameter := minf(bounds.x, bounds.y)
	var center := bounds * 0.5
	var radius := diameter * (0.46 if selected else 0.42)
	draw_circle(center, radius, INK, true, -1, true)
	draw_circle(center, radius - 1, Color(glow,0.12+0.045*wave), true, -1, true)
	draw_arc(center, radius, 0, TAU, 56, Color(glow,0.68), 1.4, true)
	for i in 2:
		var angle := PI * i + elapsed * (1.5 if selected else 0.32) + phase
		draw_arc(center, radius + 3, angle, angle+0.77, 16, glow, 2, true)
		draw_circle(center + Vector2.from_angle(angle) * (radius+3), 2.2, glow, true, -1, true)
	var dimensions: Vector2 = POSES[pose].size if hero else portrait.texture.get_size()
	var fit := minf(bounds.x / dimensions.x,bounds.y / dimensions.y)
	var extent := dimensions * fit
	var lift := (wave * 0.018 + (0.024 if selected else 0.0)) * diameter
	var sway := sin(elapsed*1.54+phase) * (0.027 if selected else 0.015)
	if action == &"Mover":
		lift += absf(sin(elapsed*PI*7))*diameter*0.05
	if is_processing() and action == &"Attacker":
		sway += [-0.03,0.0,-0.11,0.08][pose]
	draw_set_transform(center + Vector2(0, -lift), sway)
	var dest := Rect2(-extent*0.5, extent)
	if hero:
		draw_texture_rect_region(COURIER, dest, POSES[pose])
	else:
		draw_texture_rect(portrait.texture, dest, false)
	draw_set_transform(Vector2.ZERO)
