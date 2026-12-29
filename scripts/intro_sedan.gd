extends RefCounted
## Coordinates below are in metres, with -Z pointing towards the headlights.
const RADIUS := .41
const DRIVER := preload("res://models/player/remy.fbx")
const PAINT := preload("res://shaders/intro_coachwork.gdshader")
const GLASS := preload("res://shaders/intro_sedan_glass.gdshader")
const SPRAY := preload("res://shaders/intro_spray.gdshader")
var chassis: Node3D
var body: Node3D
var cabin: Node3D
var wheel_mounts := {}
var lamps: Array[OmniLight3D] = []
var brake: StandardMaterial3D
var blades: Array[Node3D] = []
var sprays: Array[CPUParticles3D] = []
var sk: Skeleton3D
var head: int
var head_rest: Basis
var roll := 0.
var last_speed := 0.
var braking := 0.
var front_glass: ShaderMaterial


func setup(car: Node3D, sedan: Node3D, wheels: Array[Node3D]) -> void:
	chassis = car
	body = sedan
	cabin = Node3D.new()
	body.add_child(cabin)
	cabin.rotation.y = -body.rotation.y
	for light in car.get_children():
		if light is OmniLight3D:
			lamps.append(light)
	for wheel in wheels:
		var mount := chassis.global_transform.affine_inverse() * wheel.global_transform
		mount.origin.y = RADIUS + .002
		wheel_mounts[wheel] = mount
		if mount.origin.z > 0.:
			_spray(mount.origin)
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() in wheels:
			continue
		for i in mesh.mesh.get_surface_count():
			var original: Material = mesh.mesh.surface_get_material(i)
			if not original:
				continue
			var key := original.resource_name
			if key == "Metallic" and mesh.name.begins_with("body"):
				_clear_fixed_wipers(mesh)
			if key == "tail_light":
				brake = mesh.get_surface_override_material(i)
			if key not in ["Glass","paint_whitee","paint2"]:
				continue
			var m := ShaderMaterial.new()
			m.shader = GLASS if key == "Glass" else PAINT
			m.set_shader_parameter("to_body", cabin.global_transform.affine_inverse() * mesh.global_transform)
			if key == "Glass":
				if mesh.name.begins_with("body"):
					front_glass = m
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				m.set_shader_parameter("lacquer",Color("a38c70") if key == "paint_whitee" else Color("502220"))
				m.set_shader_parameter("wear",preload("res://models/forest/approach/gravelly_sand_diff_1k.jpg"))
			mesh.set_surface_override_material(i,m)
	_driver()
	_fittings()


# The two fixed arms share a surface with all of the chrome. Only remove
# triangles touching the blades above the windscreen, retaining the hinges.
func _clear_fixed_wipers(mesh: MeshInstance3D) -> void:
	if mesh.mesh.get_surface_count() != 1:
		return
	var arrays := mesh.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var part := PackedByteArray()
	part.resize(v.size())
	var local := cabin.global_transform.affine_inverse()*mesh.global_transform
	for i in v.size():
		var p := local*v[i]
		var x := p.x-.501 if p.x > 0. else p.x
		# In car space both blades occupy the same narrow band, 501 mm apart.
		if x > -.45 and x < -.28 and p.y > 1.53 and p.y < 1.64 and p.z > -.69 and p.z < -.63:
			part[i] = 1
	var kept := PackedInt32Array()
	for i in range(0,idx.size(),3):
		if part[idx[i]] or part[idx[i+1]] or part[idx[i+2]]:
			continue
		kept.append(idx[i])
		kept.append(idx[i+1])
		kept.append(idx[i+2])
	if kept.size() == idx.size():
		return
	var replacement := ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = kept
	replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},mesh.mesh.surface_get_format(0))
	if replacement.get_surface_count() == 0:
		return
	replacement.surface_set_material(0,mesh.mesh.surface_get_material(0))
	mesh.mesh = replacement


func _driver() -> void:
	var actor := DRIVER.instantiate() as Node3D
	cabin.add_child(actor)
	actor.rotation.y = PI
	actor.scale = Vector3.ONE * .49
	actor.position = Vector3(-.335,-.203,-.038)
	var player := actor.get_node("AnimationPlayer") as AnimationPlayer
	player.stop()
	player.active = false
	sk = actor.get_node("Skeleton3D")
	sk.reset_bone_poses()
	# Remy faces +Z in skeleton space. Bend legs below the dashboard,
	# shoulders slightly forward, wrists at the sides of the steering wheel.
	_aim("Spine","Spine1", Vector3(0,1,.083))
	for side in ["Left","Right"]:
		var x := 1. if side == "Left" else -1.
		_aim(side+"UpLeg",side+"Leg",Vector3(.08*x,-.06,1))
		_aim(side+"Leg",side+"Foot",Vector3(0,-1,.46))
		_aim(side+"Arm",side+"ForeArm",Vector3(.12*x,-.39,.92))
		_aim(side+"ForeArm",side+"Hand",Vector3(-.16*x,.39,.91))
		_aim(side+"Hand",side+"HandMiddle1",Vector3(-.08*x,.06,1.))
		for digit in ["Index","Middle","Ring","Pinky"]:
			_aim(side+"Hand"+digit+"1",side+"Hand"+digit+"2",Vector3(-.46*x,.04,.88))
			_aim(side+"Hand"+digit+"2",side+"Hand"+digit+"3",Vector3(-.94*x,-.13,.14))
	head = sk.find_bone("mixamorig_Head")
	head_rest = sk.get_bone_global_pose(head).basis
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = 1 << 7
	# Confine instrument bounce to the driver, even through the glass.
	var dash := OmniLight3D.new()
	dash.light_cull_mask = 1 << 7
	dash.position = Vector3(-.24,1.26,-.65)
	dash.light_color = Color(.94,.61,.33)
	dash.light_energy = .079
	dash.omni_range = 1.12
	dash.light_volumetric_fog_energy = 0.
	cabin.add_child(dash)


func _aim(bone: String, tip: String, direction: Vector3) -> void:
	var id := sk.find_bone("mixamorig_"+bone)
	var child := sk.find_bone("mixamorig_"+tip)
	var pose := sk.get_bone_global_pose(id)
	var axis := (sk.get_bone_global_pose(child).origin - pose.origin).normalized()
	pose.basis = Basis(Quaternion(axis,direction.normalized())) * pose.basis
	sk.set_bone_global_pose(id,pose)


func _part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = pos
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _fittings() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("343536")
	steel.metallic = .77
	steel.roughness = .34
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("151516")
	var tilt := Node3D.new()
	cabin.add_child(tilt)
	tilt.position = Vector3(0,1.698,-.613)
	tilt.rotation.x = .563
	for mount in [-.19,.311]:
		var pivot := Node3D.new()
		tilt.add_child(pivot)
		pivot.position.x = mount
		blades.append(pivot)
		_part(pivot,Vector3(0,-.112,-.007),Vector3(.009,.224,.009),steel)
		_part(pivot,Vector3(0,-.245,0),Vector3(.013,.236,.012),rubber)
	# Fictional plate, matching the date of the memory sequence.
	_part(cabin,Vector3(0,.799,2.873),Vector3(.475,.13,.022),steel)
	var plate := Label3D.new()
	plate.position = Vector3(0,.798,2.886)
	plate.text = "19-86 МШ"
	plate.pixel_size = .002
	plate.font_size = 39
	plate.outline_size = 1
	plate.modulate = Color(.47,.44,.36)
	plate.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	cabin.add_child(plate)


func _spray(hub: Vector3) -> void:
	var trail := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.14,.095)
	quad.material = ShaderMaterial.new()
	quad.material.shader = SPRAY
	trail.mesh = quad
	trail.local_coords = false
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.position = Vector3(hub.x,.085,hub.z+.26)
	trail.amount = 125
	trail.lifetime = .315
	trail.gravity = Vector3(0,-8.1,0)
	trail.direction = Vector3(signf(hub.x)*.31,.7,1.).normalized()
	trail.spread = 20.
	trail.initial_velocity_min = 1.35
	trail.initial_velocity_max = 3.95
	trail.scale_amount_min = .38
	trail.scale_amount_max = 2.2
	trail.color_ramp = Gradient.new()
	trail.color_ramp.colors = PackedColorArray([Color(.62,.7,.78,.59), Color(.45,.54,.62,0.)])
	chassis.add_child(trail)
	sprays.append(trail)


func update(t: float, dt: float, speed: float, steer: float) -> void:
	var moving := clampf(speed/7.,0.,1.)
	var stopping := speed < last_speed-.001 or (speed < .12 and t < 44.5)
	braking = move_toward(braking, 1. if stopping else 0., dt*8.)
	last_speed = speed
	body.position.y = .077 + moving*(.011*sin(t*9.)+.007*sin(t*3.7))
	body.rotation.z = moving*(.006*sin(t*2.3) - .09*steer)
	body.rotation.x = -.014 * braking * moving
	roll = fmod(roll + speed*dt/RADIUS,TAU)
	for wheel in wheel_mounts:
		var pose: Transform3D = wheel_mounts[wheel]
		var turn := steer if pose.origin.z < 0. else 0.
		pose.basis = Basis(Vector3.UP,turn)*Basis(Vector3.LEFT,roll)*pose.basis
		wheel.global_transform = chassis.global_transform * pose
	var sweep := .77*cos(t*4.6)-.14
	for pivot in blades:
		pivot.rotation.z = sweep
	if front_glass:
		front_glass.set_shader_parameter("blade",sweep)
	if brake:
		brake.emission_energy_multiplier = 1.3 + 4.2*braking
	for lamp in lamps:
		lamp.light_energy = .074 + .24*braking
	for trail in sprays:
		trail.emitting = speed > .85
		trail.color = Color(1,1,1,moving)
	# A short glance towards the radio, then eyes back on the bend.
	var glance := smoothstep(15.33,15.8,t) * (1.-smoothstep(16.26,16.65,t))
	var yaw := steer*.9+.025*sin(t*1.8)-glance*.16
	var pitch := -.055+.085*braking+.128*glance+.015*sin(t*2.)
	var pose := sk.get_bone_global_pose(head)
	pose.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*head_rest
	sk.set_bone_global_pose(head,pose)
