extends RefCounted
## Architectural joinery attached in the local space of each imported structure.
## Two instanced meshes for an entire district, regardless of the number of bays.
const IRON := Color("352631")
const TIMBER := Color("70402e")
const COPPER := Color("996042")
const OCHRE := Color("d18d4e")
const GOLD := Color("d3a66e")
const STONE := Color("c3a986")
const ENAMEL := Color("27504e")
const LAMP := Color("ffcf65")
const INDIGO := Color("313359")

var frame: Transform3D
var beams := []
var rounds := []

static func build(city) -> void:
	var work := new()
	work._dress(city)

func _dress(city) -> void:
	var sites := {"quay_house": _house, "pilot_light": _beacon}
	match city.chapter:
		0: sites.merge({"whale_lock": _lock, "hull_market": _market})
		1: sites.merge({"lung_garden": _glasshouse})
		2: sites.merge({"council_hall": _hall, "fire_box": _furnace})
		3: sites.merge({"seal_gantry": _press})
	for id in sites:
		var structure := city.space.get_node_or_null(id) as MultiMeshInstance3D
		if not structure:
			continue
		for i in structure.multimesh.instance_count:
			frame = structure.transform * structure.multimesh.get_instance_transform(i)
			sites[id].call()
	if city.chapter == 0:
		_lock_bearing(city)
	elif city.chapter == 3:
		# A fixed outer frame around the rotating calendar leaves both dials free.
		frame = city.calendar.transform
		_observatory(city)
	var group := Node3D.new()
	group.name = "Architecture"
	city.space.add_child(group)
	var finish: Material = city.space.get_node("quay_house").material_override
	_batch(group, "Joinery", beams, BoxMesh.new(), finish)
	var drum := CylinderMesh.new()
	drum.radial_segments = 24
	drum.rings = 0
	drum.height = 1.0
	_batch(group, "TurnedWork", rounds, drum, finish)

func _batch(group: Node3D, label: String, pieces: Array, mesh: Mesh, finish: Material) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = pieces.size()
	for i in pieces.size():
		batch.set_instance_transform(i,pieces[i][0])
		batch.set_instance_color(i,pieces[i][1].srgb_to_linear())
	var body := MultiMeshInstance3D.new()
	body.name = label
	body.multimesh = batch
	body.material_override = finish
	group.add_child(body)

func _box(center: Vector3, size: Vector3, paint: Color, basis := Basis.IDENTITY) -> void:
	beams.append([frame * Transform3D(basis * Basis.from_scale(size), center), paint])

func _drum(center: Vector3, radius: float, h: float, paint: Color, front := false) -> void:
	var axis := Basis(Vector3.RIGHT, PI * .5) if front else Basis.IDENTITY
	rounds.append([frame * Transform3D(axis * Basis.from_scale(Vector3(2*radius,h,2*radius)),center), paint])

func _bar(a: Vector3, b: Vector3, width: float, paint: Color, height := 0.0) -> void:
	var axis := Vector3.UP if absf(a.direction_to(b).y) < .99 else Vector3.RIGHT
	_box((a+b)*.5,Vector3(width,height if height > 0 else width,a.distance_to(b)+width*.16),
		paint, Basis.looking_at(b-a,axis))

func _house() -> void:
	# Projecting attic, glazed gable, carved eaves and ridge chimney.
	_box(Vector3(0,1.45,.85),Vector3(2.41,.11,.18),TIMBER)
	for k in [-1,1]:
		_bar(Vector3(0,2.128,.94),Vector3(k*1.218,1.48,.94),.107,IRON)
		_bar(Vector3(0,2.17,.94),Vector3(k*1.236,1.516,.94),.048,OCHRE)
		_bar(Vector3(k*.78,1.49,.92),Vector3(k*.46,1.8,.92),.084,TIMBER)
		_box(Vector3(k*.36,1.625,.842),Vector3(.105,.318,.15),TIMBER)
	_box(Vector3(0,1.68,.851),Vector3(.624,.397,.181),IRON)
	_box(Vector3(0,1.68,.956),Vector3(.452,.24,.046),LAMP)
	_box(Vector3(0,1.71,.99),Vector3(.052,.413,.06),TIMBER)
	_box(Vector3(0,1.903,.95),Vector3(.8,.078,.34),COPPER)
	_box(Vector3(0,2.134,0),Vector3(.186,.128,2.08),COPPER)
	_drum(Vector3(.707,2.16,-.39),.178,.122,IRON)

func _beacon() -> void:
	# A keeper's balcony around the lens.
	_drum(Vector3(0,-.026,0),1.263,.135,IRON)
	for i in 16:
		var v := Vector3.BACK.rotated(Vector3.UP,TAU*i/16)
		var w := Vector3.BACK.rotated(Vector3.UP,TAU*(i+1)/16)
		_drum(v*1.198+Vector3.UP*.253,.035,.51,COPPER)
		_bar(v*1.198+Vector3.UP*.499,w*1.198+Vector3.UP*.499,.047,GOLD)
		if i%2 == 0:
			_bar(v*1.218,v*.601-Vector3.UP*.482,.1,TIMBER)
			_bar(v*1.148+Vector3.UP*1.712,v*.152+Vector3.UP*2.353,.047,OCHRE)
	_drum(Vector3.DOWN*.288,.711,.423,TIMBER)

func _lock_bearing(city) -> void:
	# The lock wheel is mounted farther forward than the slanted shell.
	# Span the gap along the optical axis so its existing motor can still turn.
	var housing := city.space.get_node("whale_lock") as MultiMeshInstance3D
	var shell := housing.multimesh.get_instance_transform(0)
	var motor := city.drive.get_parent() as Node3D
	var axle: Transform3D = city.space.global_transform.affine_inverse() * motor.global_transform
	axle.basis = axle.basis.orthonormalized().scaled(Vector3.ONE*city.units)
	var hub := axle * Vector3.FORWARD*.31
	var rear := shell * Vector3(-4.492,6.77,.614)
	frame = axle
	_drum(Vector3.FORWARD*.338,.35,.179,IRON,true)
	_drum(Vector3.FORWARD*.213,.199,.209,OCHRE,true)
	frame = Transform3D.IDENTITY
	_bar(hub,rear,.239*city.units,IRON)
	var foot := shell * Vector3(-5.32,3.48,.693)
	var shoulder := shell * Vector3(-2.67,6.61,.931)
	_bar(hub,foot,.19*city.units,IRON)
	_bar(hub,shoulder,.175*city.units,TIMBER)
	_bar(foot,rear,.26*city.units,TIMBER)
	_bar(shoulder,rear,.21*city.units,COPPER)
	_bar(rear,shoulder.lerp(foot,.5),.105*city.units,OCHRE)

func _lock() -> void:
	# Reinforce both piers and extend a watch gallery across the whale's brow.
	for x in [-4.42,3.39]:
		for h in [.93,1.41,2.59,3.27]:
			_box(Vector3(x,h,1.121),Vector3(1.02,.144,.245),IRON)
			for side: int in [-1,1]:
				_drum(Vector3(x+side*.37,h,1.267),.067,.073,OCHRE,true)
		_box(Vector3(x,1.98,1.072),Vector3(.371,1.002,.18),TIMBER)
		for j in 3:
			_box(Vector3(x,1.71+.265*j,1.182),Vector3(.207,.176,.06),LAMP)
	var profile := PackedVector2Array([Vector2(-3.56,3.18),Vector2(-2.76,4.18),Vector2(-1.71,4.65),
		Vector2(1.12,4.97),Vector2(3.11,5.23),Vector2(3.92,5.52),Vector2(4.86,6.124)])
	for i in range(1,profile.size()):
		var a := Vector3(profile[i-1].x,profile[i-1].y,1.02)
		var b := Vector3(profile[i].x,profile[i].y,1.02)
		_bar(a,b,.209,IRON)
		_bar(a+Vector3.BACK*.105,b+Vector3.BACK*.105,.073,OCHRE)
	# Recessed, sloping bank of portholes with brass pressure rims.
	for i in 7:
		var x := -.63 + .778*i
		var h := 5.839+x*.196
		_drum(Vector3(x,h,1.047),.353,.22,IRON,true)
		_drum(Vector3(x,h,1.185),.284,.09,OCHRE,true)
		_drum(Vector3(x,h,1.24),.214,.07,LAMP if i in [1,4,5] else ENAMEL,true)
		_box(Vector3(x,h,1.286),Vector3(.476,.047,.047),TIMBER)
	for i in 9:
		var x := -1.27 + i*.684
		var p := Vector3(x,6.448+x*.241,1.326)
		_bar(p-Vector3.UP*.65-Vector3.BACK*.355,p+Vector3.BACK*.39,.104,TIMBER)
		_drum(p+Vector3.UP*.228+Vector3.BACK*.375,.046,.555,IRON)
		if i == 8:
			continue
		var q := p+Vector3(.684,.165,0)
		_bar(p,q,.96,TIMBER,.153)
		for rise in [.03,.484]:
			var offset := Vector3(0,rise,.388)
			_bar(p+offset,q+offset,.062,OCHRE)
	_bar(Vector3(-1.48,7.41,1.06),Vector3(3.692,8.707,1.06),.122,IRON)
	_bar(Vector3(-1.48,7.47,1.128),Vector3(3.692,8.767,1.128),.042,GOLD)

func _eaves(base: Vector3, span: float, depth: float) -> void:
	# Upturned tile courses with a rolled edge and a suspended lantern at each tip.
	for side: int in [-1,1]:
		for i in 6:
			var run := span / 12.0
			var tip := maxf(0.0,i-3.0)
			var next := maxf(0.0,i-2.0)
			var a := base+Vector3(side*run*i,tip*tip*.044,0)
			var b := base+Vector3(side*run*(i+1),next*next*.044,0)
			_bar(a,b,depth,IRON,.157)
			_bar(a+Vector3.UP*.085,b+Vector3.UP*.085,depth,ENAMEL,.067)
			var front := Vector3.BACK*(depth*.5)
			_bar(a+front,b+front,.081,COPPER,.134)
			_bar(a+front+Vector3.UP*.09,b+front+Vector3.UP*.09,.066,OCHRE)
			_bar(a+front+Vector3.UP*.131,a-front+Vector3.UP*.131,.072,IRON)
			if i==5:
				var drop := a+front
				_bar(drop,drop-Vector3.UP*.911,.029,IRON)
				_drum(drop-Vector3.UP*.579,.119,.292,LAMP)
				for rise: float in [.408,.735]:
					_drum(drop-Vector3.UP*rise,.147,.057,TIMBER)

func _market() -> void:
	# A roof lantern and vent slats follow the curve of the vaulted market.
	_eaves(Vector3(0,3.374,.202),4.81,1.694)
	_box(Vector3(0,2.94,.239),Vector3(3.456,.763,1.206),TIMBER)
	for i in 11:
		var p := Vector3((i-5)*.294,3.021,.858)
		_box(p,Vector3(.224,.398,.093),ENAMEL)
		_box(p+Vector3.BACK*.061,Vector3(.166,.259,.04),LAMP if i%4==1 else COPPER)
		_box(p+Vector3.BACK*.083,Vector3(.046,.361,.049),IRON)
	for side: int in [-1,1]:
		for i in 2:
			var z := -.249+i*.979
			_bar(Vector3(side*1.541,2.571,z),Vector3(side*2.086,3.382,z),.144,TIMBER)
			_bar(Vector3(side*1.652,2.571,z),Vector3(side*2.561,2.245,z),.141,COPPER)
			_bar(Vector3(side*2.561,2.245,z),Vector3(side*3.165,1.581,z),.136,COPPER)
			_bar(Vector3(side*3.165,1.581,z),Vector3(side*3.241,.058,z),.126,TIMBER)
		for i in 6:
			var x := side*(.368+i*.465)
			var top := 1.052+1.85*sqrt(1.0-pow(x/3.2,2.0))
			_box(Vector3(x,(top+1.864)*.5,1.526),Vector3(.097,top-1.851,.129),TIMBER)
			if i<5:
				_box(Vector3(x,1.991,1.533),Vector3(.452,.244,.081),ENAMEL)
	_box(Vector3(0,1.831,1.518),Vector3(5.66,.123,.231),TIMBER)
	_box(Vector3(0,1.896,1.627),Vector3(5.7,.039,.071),OCHRE)
	_drum(Vector3(0,2.18,1.649),.414,.193,IRON,true)
	_drum(Vector3(0,2.18,1.786),.348,.127,OCHRE,true)
	_drum(Vector3(0,2.18,1.872),.266,.094,LAMP,true)
	for i in 4:
		var angle := i*PI*.5
		_bar(Vector3(0,2.18,1.932),Vector3(cos(angle)*.283,2.18+sin(angle)*.283,1.932),.044,TIMBER)

func _glasshouse() -> void:
	# Curved, cantilevered viewing decks. Open between the columns at ground level.
	for side: int in [-1,1]:
		var center := Vector3(side*2.41,0,0)
		for i in range(-2,9):
			var a := Vector3.BACK.rotated(Vector3.UP,side*i*PI/14)
			var b := Vector3.BACK.rotated(Vector3.UP,side*(i+1)*PI/14)
			var foot := center+a*2.49
			_bar(center+a*2.42+Vector3.UP*.074,center+b*2.42+Vector3.UP*.074,.295,ENAMEL,.148)
			_drum(foot+Vector3.UP*.437,.089,.917,STONE)
			_drum(foot+Vector3.UP*.78,.134,.125,OCHRE)
			_bar(center+a*2.491+Vector3.UP*.986,center+b*2.491+Vector3.UP*.986,.553,ENAMEL,.157)
			_bar(foot+Vector3.UP*.43,foot+a*.284+Vector3.UP*.876,.094,COPPER)
			_drum(foot+a*.227+Vector3.UP*1.228,.033,.399,COPPER)
			for y: float in [1.065,1.414]:
				_bar(center+a*2.717+Vector3.UP*y,center+b*2.717+Vector3.UP*y,.049,GOLD)
			if i%2 == 0:
				_drum(foot+a*.227+Vector3.UP*1.475,.056,.127,LAMP)
			# Alternating raised panes in the upper copper band.
			var h := Vector3.UP*3.414
			_bar(center+a*2.277+h,center+b*2.277+h,.12,ENAMEL,.187)
			_bar(center+a*2.32+h,center+b*2.32+h,.055,GOLD,.054)
		for i in range(-1,6):
			var v := Vector3.BACK.rotated(Vector3.UP,side*i*PI*.1)
			_bar(center+v*2.32+Vector3.UP*3.428,center+v*2.06+Vector3.UP*4.146,.068,OCHRE)
			_bar(center+v*2.06+Vector3.UP*4.146,center+v*1.568+Vector3.UP*4.763,.066,OCHRE)
			_bar(center+v*1.568+Vector3.UP*4.763,center+v*.87+Vector3.UP*5.223,.057,OCHRE)
			_drum(center+v*2.329+Vector3.UP*3.417,.092,.251,STONE)
		_drum(center+Vector3.UP*5.422,.52,.073,ENAMEL)
		_drum(center+Vector3.UP*5.626,.241,.118,LAMP)
		_drum(center+Vector3.UP*5.996,.065,.399,COPPER)
	# Main doors and their fanlight.
	_box(Vector3(0,.802,2.621),Vector3(.066,1.609,.094),ENAMEL)
	_box(Vector3(0,1.19,2.627),Vector3(.96,.084,.11),ENAMEL)
	for i in 4:
		_box(Vector3(0,.063-i*.092,2.74+i*.183),Vector3(1.434+.19*i,.123,.353),STONE)

func _furnace() -> void:
	for side: int in [-1,1]:
		var x := side*1.36
		var y := 3.39 if side < 0 else 2.693
		_drum(Vector3(x,y-.422,-.86),.353,.255,IRON)
		_drum(Vector3(x,y-.32,-.86),.386,.057,OCHRE)
		_drum(Vector3(x,y+.009,-.86),.289,.17,TIMBER)
		_drum(Vector3(x,y+.098,-.86),.209,.035,IRON)
		_box(Vector3(.96*side,.354,1.39),Vector3(1.084,.113,.125),TIMBER)
		_box(Vector3(.96*side,.767,1.39),Vector3(1.084,.099,.125),TIMBER)
	_box(Vector3(0,2.102,.039),Vector3(1.178,.231,1.811),IRON)
	for i in 5:
		_box(Vector3(0,2.234,.68-i*.34),Vector3(1.07,.101,.143),COPPER)

func _hall() -> void:
	# Screened clerestory around a stepped roof, stone capitals, copper fluting.
	for i in 20:
		var a := Vector3.BACK.rotated(Vector3.UP,TAU*i/20)
		var b := Vector3.BACK.rotated(Vector3.UP,TAU*(i+1)/20)
		var foot := a*3.025
		_drum(foot+Vector3.UP*.466,.233,.119,TIMBER)
		_drum(foot+Vector3.UP*.617,.218,.091,OCHRE)
		_drum(foot+Vector3.UP*2.134,.231,.142,OCHRE)
		_drum(foot+Vector3.UP*2.262,.265,.115,STONE)
		_drum(foot+a*.11+Vector3.UP*1.419,.025,1.288,COPPER)
		# Recess the fascia at the two gear housings.
		var recess := .183 if i in [1,2,17,18] else 0.
		for height: float in [2.382,2.756,3.017]:
			var r := (3.394 if height < 3 else 3.208) - recess
			_bar(a*r+Vector3.UP*height,b*r+Vector3.UP*height,.139,IRON if height < 2.5 else OCHRE,.087)
		_bar(a*(3.386-recess)+Vector3.UP*2.55,b*(3.386-recess)+Vector3.UP*2.55,.128,ENAMEL,.235)
		for j in 3:
			var center := a.lerp(b,(j+1)*.25)*(3.401-recess)+Vector3.UP*2.55
			_drum(center,.055,.173,LAMP if j == 1 else OCHRE)
		_bar(a*2.231+Vector3.UP*3.122,a*1.493+Vector3.UP*3.523,.068,COPPER)
		_bar(a*1.493+Vector3.UP*3.523,a*.694+Vector3.UP*3.765,.067,OCHRE)
		if i%2 == 0:
			_drum(a*3.14+Vector3.UP*3.484,.086,.215,OCHRE)
		_bar(a*3.389-Vector3.UP*.112,b*3.389-Vector3.UP*.112,.237,TIMBER,.263)
		_drum(a*3.33-Vector3.UP*.319,.141,.625,STONE)
		_bar(a*3.279-Vector3.UP*.592,b*3.279-Vector3.UP*.592,.326,COPPER,.138)
	for side: int in [-1,1]:
		var x := side*.778
		_box(Vector3(x,.281,3.405),Vector3(.23,.623,.864),COPPER)
		_box(Vector3(x,.621,3.405),Vector3(.306,.104,.939),STONE)
		_drum(Vector3(x,.883,3.746),.121,.506,IRON)
		_drum(Vector3(x,1.278,3.746),.193,.381,LAMP)
		_drum(Vector3(x,1.491,3.746),.23,.087,COPPER)

func _press() -> void:
	# Counterbraced supports and layered enamel key plates on the press.
	_eaves(Vector3(0,5.224,.054),6.89,1.617)
	_box(Vector3(0,5.073,-.04),Vector3(5.109,.262,.677),TIMBER)
	_box(Vector3(0,4.532,-.485),Vector3(4.679,.762,.652),INDIGO)
	_box(Vector3(0,-.287,.492),Vector3(5.509,.639,1.132),IRON)
	_box(Vector3(0,-.557,.559),Vector3(5.911,.167,1.302),COPPER)
	for i in range(-5,6):
		_box(Vector3(i*.471,-.228,1.08),Vector3(.26,.228,.168),TIMBER)
		_box(Vector3(i*.471,-.228,1.171),Vector3(.111,.102,.041),OCHRE)
	for side: int in [-1,1]:
		var x := side*2.44
		for h: float in [.824,1.049,3.42,3.651]:
			_drum(Vector3(x,h,0),.395,.102,OCHRE)
		for d: int in [-1,1]:
			_drum(Vector3(x+d*.279,2.232,.032),.071,2.614,IRON)
			_bar(Vector3(x+d*.277,3.256,.069),Vector3(x+d*.523,3.782,.069),.093,OCHRE)
		_drum(Vector3(x,4.312,.691),.129,.131,LAMP,true)
		_drum(Vector3(x,4.312,.763),.063,.102,IRON,true)
		_box(Vector3(x,.164,1.147),Vector3(.797,.209,.137),INDIGO)
		_box(Vector3(x,.171,1.227),Vector3(.649,.044,.076),GOLD)
		_bar(Vector3(x,.33,.331),Vector3(x,.33,1.111),.102,COPPER)
		_bar(Vector3(0,5.167,.49),Vector3(side*1.914,5.167,.49),.13,IRON)
		_bar(Vector3(side*1.914,5.167,.49),Vector3(side*2.437,4.905,.49),.13,IRON)
		_bar(Vector3(side*2.437,4.905,.49),Vector3(side*2.795,4.073,.49),.13,IRON)
		for i in 6:
			_box(Vector3((i*.297+.162)*side,4.613,.466),Vector3(.157,.146,.086),INDIGO)
	_box(Vector3(0,.325,1.12),Vector3(5.84,.099,.089),OCHRE)

func _observatory(city) -> void:
	# Broken meridian with lapis enamel and a separate gilded outer rim.
	for i in range(-10,22):
		var a := Vector3.UP.rotated(Vector3.BACK,i*TAU/72.)
		var b := Vector3.UP.rotated(Vector3.BACK,(i+1)*TAU/72.)
		var offset := Vector3.FORWARD*.317
		_bar(a*6.681+offset,b*6.681+offset,.29,INDIGO,.19)
		_bar(a*6.855+offset,b*6.855+offset,.071,OCHRE)
		if i%3 == 0:
			_drum(a*6.691+offset,.274,.511,IRON,true)
			_drum(a*6.691,.212,.224,OCHRE,true)
			_drum(a*6.691+Vector3.BACK*.164,.125,.172,LAMP,true)
			_bar(a*5.78+offset,a*6.71+offset,.143,OCHRE)
		else:
			_bar(a*6.568+offset,a*6.779+offset,.064,GOLD,.066)

	# Triangulate the exposed outer gear's axle against the fixed rim.
	var motor := city.drive.get_parent() as Node3D
	var mount: Vector3 = frame.affine_inverse() * city.space.to_local(motor.global_position)
	var axis: Vector3 = frame.basis.inverse()*city.camera.basis.z
	var foot := mount - axis*(mount.z+.32)/axis.z
	_bar(foot,mount,.161,TIMBER)
	_drum(foot,.309,.331,IRON,true)
	var radial := Vector3(foot.x,foot.y,0).normalized()
	for side: int in [-1,1]:
		var anchor := radial.rotated(Vector3.BACK,side*.186)*6.678 + Vector3.FORWARD*.32
		_bar(foot,anchor,.192,INDIGO)
		_bar(foot+Vector3.BACK*.085,anchor+Vector3.BACK*.085,.054,OCHRE)
