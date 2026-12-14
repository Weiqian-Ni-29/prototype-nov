extends "res://scripts/presentation/sculta_stage.gd"
## Independent orthographic card layer. The hinges and the spin are GLB
## tracks, while the two screen anchors are recomputed on every sample.
const UI = preload("res://scripts/presentation/card_ui.gd")
const Cards = preload("res://scripts/domain/card_catalog.gd")
const BACK = preload("res://assets/ui/lantern-card-back-slate.png")
const UNIT := 64.0
const FACE := Vector2(228,320)
var leaves := {}
var printing := Theme.new()

class Leaf:
	var root := Node3D.new()
	var mesh: MeshInstance3D
	var motion: AnimationPlayer
	var progress := 0.0
	var center := Vector2.ZERO
	var showing_front: bool:
		get:
			return mesh.global_basis.z.z > 0.0

func setup() -> void:
	name = "CardTable"
	preload("res://scripts/presentation/lettering.gd").install(printing)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	start_stage(0,Color("192334"),Color("ffdaa5"),Color("e8dcce"),0)
	viewport_3d.transparent_bg = true
	for child in space.get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = false
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	center_view(Vector3.ZERO,size.y / UNIT)

func _print(side: Node3D, texture: Texture2D, reverse: bool) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.88,2.67)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/presentation/card_foil.gdshader")
	material.set_shader_parameter("art",texture)
	var plane := MeshInstance3D.new()
	plane.mesh = sheet
	plane.material_override = material
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	side.add_child(plane)
	plane.position.z = -0.042 if reverse else 0.042
	plane.rotation.y = PI if reverse else 0.0

func _face(leaf: Leaf, card: Dictionary) -> Texture2D:
	# A single draw into a texture preserves the original illustration, Chinese
	# glyphs and costs. The viewport travels with its owner and is freed on landing.
	var ink := SubViewport.new()
	ink.size = Vector2i(FACE)
	ink.disable_3d = true
	ink.gui_disable_input = true
	ink.render_target_update_mode = SubViewport.UPDATE_ONCE
	leaf.root.add_child(ink)
	var paper := ColorRect.new()
	paper.theme = printing
	paper.size = FACE
	paper.color = Color("10242d")
	ink.add_child(paper)
	var art := UI.art(paper,card,Vector2.ZERO)
	art.size = Vector2(FACE.x,226)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.clip_contents = true
	var badge := UI.cost_badge(paper,card.cost)
	badge.position = Vector2(9,8)
	badge.add_theme_stylebox_override("panel",UI.box(Color("0f3646"),Color("ffd686"),2,21))
	badge.custom_minimum_size = Vector2(42,44)
	badge.size = badge.custom_minimum_size
	badge.get_child(0).add_theme_font_size_override("font_size",26)
	var title := UI.label(paper,card.name.get_slice(" · ",0),28,Color("fff3cd"))
	title.position = Vector2(4,232)
	title.size.x = FACE.x-8
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var caption: String = Cards.KINDS[card.kind]
	if card.kind == "partner":
		caption += "   攻 %d   命 %d" % [card.attack,card.hp]
	var kind := UI.label(paper,caption,19,UI.GOLD)
	kind.position.y = 278
	kind.size.x = FACE.x
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.frame(paper)
	return ink.get_texture()

func add_leaf(key: int, card: Dictionary, clip := "deal") -> Leaf:
	var leaf := Leaf.new()
	leaves[key] = leaf
	space.add_child(leaf.root)
	leaf.motion = animated("folio",Vector3.ZERO,clip,leaf.root)
	leaf.motion.pause()
	leaf.mesh = leaf.root.find_child("Leaf",true,false)
	_print(leaf.mesh,BACK,true)
	if not card.is_empty():
		_print(leaf.mesh,_face(leaf,card),false)
	leaf.root.hide()
	show()
	return leaf

func pose(key: int, center: Vector2, width: float, roll: float, t: float) -> void:
	var leaf: Leaf = leaves[key]
	leaf.center = center
	leaf.progress = clampf(t,0,1)
	leaf.root.visible = t >= 0.0
	var delta := (center - size*0.5)/UNIT
	leaf.root.position = Vector3(delta.x,-delta.y,0.012*(key%24))
	leaf.root.scale = Vector3.ONE * maxf(0.001,width/(UNIT*2.0))
	leaf.root.rotation.z = -roll
	leaf.motion.seek(leaf.progress * leaf.motion.current_animation_length,true)

func discard(key: int) -> void:
	if leaves.has(key):
		leaves[key].root.queue_free()
		leaves.erase(key)
	if leaves.is_empty():
		hide()

func clear_cards() -> void:
	for key in leaves.keys():
		discard(key)
