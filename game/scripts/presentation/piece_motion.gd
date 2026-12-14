extends RefCounted
## One articulated model and its base. Only the card and tooltip need a 2D crop.
const COURIER = preload("res://assets/atlas/combat.png")

var uid: int
var name: String
var root := Node3D.new()
var body := Node3D.new()
var halo: MeshInstance3D
var player: AnimationPlayer
var rest_angle: float
var scale: float
var selected := false

func play(clip: String, rate: float = 1.0) -> void:
	if player.assigned_animation != clip:
		player.play(clip,0.065)
	player.speed_scale = rate

func reset_pose(quiet: bool) -> void:
	root.scale = Vector3.ONE
	body.rotation = Vector3(0,rest_angle,0)
	halo.visible = selected
	play("idle",1.42 if selected else 1.0)
	if quiet:
		player.pause()

static func courier_portrait() -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = COURIER
	texture.region = Rect2(0,0,625,598)
	texture.filter_clip = true
	return texture
