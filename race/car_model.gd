extends Node3D
## An open-wheel race car, nose along +x, 5.6 m long and 3.2 m wide like its
## footprint in the rules. To use a finished model instead, add it as a child
## and leave `build` out.

const WHEEL_RADIUS := 0.56
## Each section along a body: x, half width, bottom, top.
const BODY := [[2.95, 0.05, 0.34, 0.42], [2.4, 0.14, 0.30, 0.52],
	[1.5, 0.26, 0.27, 0.68], [0.8, 0.38, 0.22, 0.80], [0.1, 0.42, 0.20, 0.76],
	[-0.6, 0.38, 0.20, 0.92], [-1.1, 0.30, 0.22, 1.04], [-1.9, 0.20, 0.28, 0.80],
	[-2.65, 0.09, 0.38, 0.58]]
const POD := [[0.45, 0.05, 0.30, 0.50], [0.25, 0.27, 0.22, 0.66],
	[-0.4, 0.34, 0.20, 0.68], [-1.2, 0.27, 0.20, 0.56],
	[-1.95, 0.08, 0.24, 0.40]]
const SIDES := 18

var _steering: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _flames: Node3D


func build(paint: Color, accent: Color, design := 0, engine := 0,
		tyres := 0) -> void:
	var body := _material(paint, 0.22, 0.35)
	body.clearcoat_enabled = true
	body.clearcoat_roughness = 0.08
	var trim := _material(accent, 0.25, 0.3)
	trim.clearcoat_enabled = true
	var carbon := _material(Color(0.025, 0.025, 0.028), 0.45, 0.35)
	var rubber := _material(Color(0.018, 0.018, 0.018), 0.88)
	var metal := _material(Color(0.32, 0.33, 0.35), 0.3, 0.9)

	_part(_loft(BODY), body)
	for side in [-0.7, 0.7]:
		_part(_loft(POD), body, Vector3(0, 0, side))
		_box(Vector3(0.16, 0.26, 0.46), carbon, Vector3(0.3, 0.44, side))  # intake
	# Floor, diffuser and the accent stripe along the nose.
	_box(Vector3(3.3, 0.07, 2.1), carbon, Vector3(-0.55, 0.17, 0))
	_box(Vector3(0.55, 0.28, 1.5), carbon, Vector3(-2.45, 0.28, 0))
	_box(Vector3(0.34, 0.3, 0.05), trim, Vector3(-1.55, 1.04, 0))  # fin
	_decorate(design, trim, carbon)
	# One exhaust pipe for each engine upgrade.
	for i in engine:
		var z := (i - (engine - 1) / 2.0) * 0.22
		_tube(Vector3(-2.5, 0.5, z), Vector3(-3.05, 0.5, z), 0.07, metal)
	# Cockpit, driver and the halo hoop that guards them.
	_box(Vector3(0.9, 0.14, 0.5), carbon, Vector3(0.05, 0.78, 0))
	var helmet := SphereMesh.new()
	helmet.radius = 0.2
	helmet.height = 0.4
	helmet.radial_segments = 14
	helmet.rings = 8
	_part(helmet, _material(accent.lightened(0.2), 0.15, 0.2),
		Vector3(-0.12, 0.95, 0))
	_box(Vector3(0.1, 0.1, 0.3), carbon, Vector3(0.07, 0.97, 0))  # visor
	var hoop := [Vector3(-0.62, 0.92, -0.36), Vector3(-0.25, 1.12, -0.37),
		Vector3(0.25, 1.15, -0.25), Vector3(0.55, 1.14, 0),
		Vector3(0.25, 1.15, 0.25), Vector3(-0.25, 1.12, 0.37),
		Vector3(-0.62, 0.92, 0.36)]
	for i in hoop.size() - 1:
		_tube(hoop[i], hoop[i + 1], 0.05, carbon)
	_tube(Vector3(0.55, 1.14, 0), Vector3(0.74, 0.72, 0), 0.05, carbon)
	_box(Vector3(0.28, 0.2, 0.28), carbon, Vector3(-0.78, 1.05, 0))  # air intake
	# Front wing: three stacked elements between end plates.
	for i in 3:
		var element := _box(Vector3(0.3, 0.045, 2.9),
			carbon if i == 0 else body if i == 1 else trim,
			Vector3(2.92 - i * 0.2, 0.2 + i * 0.075, 0))
		element.rotation.z = -0.14 * i
	for side in [-1.47, 1.47]:
		_box(Vector3(0.75, 0.34, 0.05), body, Vector3(2.72, 0.32, side))
	for side in [-0.12, 0.12]:
		_tube(Vector3(2.7, 0.26, side), Vector3(2.55, 0.4, side), 0.035, carbon)
	# Rear wing: main plane, flap, end plates and the pylon holding it.
	_box(Vector3(0.52, 0.05, 1.9), carbon, Vector3(-2.72, 1.18, 0)).rotation.z = -0.18
	_box(Vector3(0.3, 0.045, 1.9), body, Vector3(-3.0, 1.38, 0)).rotation.z = -0.45
	for side in [-0.99, 0.99]:
		_box(Vector3(0.85, 0.7, 0.05), body, Vector3(-2.84, 1.12, side))
		_box(Vector3(0.85, 0.12, 0.055), trim, Vector3(-2.84, 1.43, side))
	_tube(Vector3(-2.5, 0.55, 0), Vector3(-2.75, 1.15, 0), 0.07, carbon)
	_box(Vector3(0.06, 0.12, 0.2), _material(Color(0.9, 0.02, 0.02), 0.3),
		Vector3(-2.73, 0.45, 0))  # rain light
	# Mirrors.
	for side in [-0.66, 0.66]:
		_box(Vector3(0.1, 0.14, 0.28), body, Vector3(0.72, 0.9, side))
		_tube(Vector3(0.72, 0.84, side), Vector3(0.62, 0.66, side * 0.55), 0.025,
			carbon)
	# The tyre stripe shows the upgrade: yellow as standard, then white, blue, red.
	const STRIPES := [Color(0.95, 0.72, 0.05), Color(0.92, 0.93, 0.95),
		Color(0.1, 0.55, 0.95), Color(0.9, 0.05, 0.05)]
	var stripe := _material(STRIPES[clampi(tyres, 0, 3)], 0.6)
	for front in [true, false]:
		for side in [-1.0, 1.0]:
			_wheel(front, side, rubber, metal, carbon, stripe)
	_merge(self)
	for wheel in _wheels:
		_merge(wheel)
	_flames = Node3D.new()
	_flames.visible = false
	add_child(_flames)
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(0.45, 0.7, 1.0, 0.85)
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-0.2, 0.2]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.16
		cone.height = 1.3
		cone.radial_segments = 8
		_part(cone, fire, Vector3(-3.5, 0.5, side), _flames).rotation.z = PI / 2


## Nitro fire out of the back.
func show_boost(on: bool) -> void:
	_flames.visible = on


## The chosen design, on top of the side pods and along the nose.
func _decorate(design: int, trim: Material, carbon: Material) -> void:
	match design:
		0:  # Stripe
			_box(Vector3(1.25, 0.03, 0.13), trim,
				Vector3(1.85, 0.66, 0)).rotation.z = -0.17
			for side in [-0.7, 0.7]:
				_box(Vector3(1.5, 0.04, 0.14), trim, Vector3(-0.4, 0.69, side))
		1:  # Twin stripes
			for offset in [-0.09, 0.09]:
				_box(Vector3(1.25, 0.03, 0.06), trim,
					Vector3(1.85, 0.66, offset)).rotation.z = -0.17
				for side in [-0.7, 0.7]:
					_box(Vector3(1.5, 0.04, 0.07), trim,
						Vector3(-0.4, 0.69, side + offset * 1.5))
		2:  # Flames
			var orange := _material(Color(1.0, 0.35, 0.0), 0.35)
			var yellow := _material(Color(1.0, 0.82, 0.05), 0.35)
			for side in [-0.7, 0.7]:
				for i in 3:
					var z: float = side + (i - 1) * 0.17
					_flat([Vector2(0.45, z - 0.09), Vector2(0.45, z + 0.09),
						Vector2(-1.15 + absf(i - 1) * 0.45, z)], 0.7, orange)
					_flat([Vector2(0.45, z - 0.05), Vector2(0.45, z + 0.05),
						Vector2(-0.4 + absf(i - 1) * 0.3, z)], 0.71, yellow)
		3:  # Chequered
			for side in [-0.7, 0.7]:
				for x in 6:
					for z in 3:
						_box(Vector3(0.22, 0.03, 0.15),
							trim if (x + z) % 2 == 0 else carbon,
							Vector3(0.1 - x * 0.22, 0.69, side + (z - 1) * 0.15))
		4:  # Star
			for side in [-0.7, 0.7]:
				var points := []
				for i in 10:
					var reach := 0.34 if i % 2 == 0 else 0.14
					points.append(Vector2(-0.4, side)
						+ Vector2.from_angle(i * PI / 5) * reach)
				_flat(points, 0.7, trim)


## A flat shape lying at `height`, from points on the ground plane.
func _flat(points: Array, height: float, material: Material) -> void:
	var flat := PackedVector2Array(points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for index in Geometry2D.triangulate_polygon(flat):
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2.ZERO)
		surface.add_vertex(Vector3(flat[index].x, height, flat[index].y))
	surface.index()
	_part(surface.commit(), material)


## Turns the front wheels (`steer` from -1 left to 1 right) and rolls them all.
func move_wheels(steer: float, speed: float, dt: float) -> void:
	for pivot in _steering:
		pivot.rotation.y = lerpf(pivot.rotation.y, -steer * 0.34,
			1 - exp(-14 * dt))
	for wheel in _wheels:
		wheel.rotation.z = fmod(wheel.rotation.z - speed / WHEEL_RADIUS * dt, TAU)


func _wheel(front: bool, side: float, rubber: Material, metal: Material,
		carbon: Material, stripe: Material) -> void:
	var width := 0.52 if front else 0.68
	var x := 1.55 if front else -1.65
	var pivot := Node3D.new()
	pivot.position = Vector3(x, WHEEL_RADIUS, side * (1.6 - width / 2))
	add_child(pivot)
	if front:
		_steering.append(pivot)
	var wheel := Node3D.new()
	pivot.add_child(wheel)
	_wheels.append(wheel)
	_part(_tyre(width), rubber, Vector3.ZERO, wheel)
	var face := side * (width / 2 + 0.004)
	var band := TorusMesh.new()  # the compound stripe on the side wall
	band.inner_radius = 0.425
	band.outer_radius = 0.455
	band.rings = 28
	band.ring_segments = 6
	var painted := _part(band, stripe, Vector3(0, 0, face), wheel)
	painted.rotation.x = PI / 2
	painted.scale.y = 0.2
	var rim := CylinderMesh.new()
	rim.top_radius = 0.34
	rim.bottom_radius = 0.34
	rim.height = width * 0.96
	rim.radial_segments = 24
	_part(rim, carbon, Vector3.ZERO, wheel).rotation.x = PI / 2
	# Spokes and a centre nut, so the wheel is seen to turn.
	for i in 5:
		var spoke := _box(Vector3(0.3, 0.05, 0.02), metal, Vector3.ZERO, wheel)
		var turn := i * TAU / 5
		spoke.position = Vector3(cos(turn) * 0.17, sin(turn) * 0.17,
			side * width * 0.49)
		spoke.rotation.z = turn
	_box(Vector3(0.09, 0.09, 0.05), metal, Vector3(0, 0, side * width * 0.5), wheel)
	# Two wishbones and the drive shaft back to the body.
	var hub := Vector3(x, WHEEL_RADIUS, side * (1.6 - width))
	for end in [Vector3(x + 0.42, 0.62, side * 0.26),
			Vector3(x - 0.42, 0.62, side * 0.26),
			Vector3(x + 0.3, 0.3, side * 0.24)]:
		_tube(end, hub, 0.03, carbon)


## Replaces the parts directly under `parent` with one mesh for each material,
## which a phone draws far faster than dozens of small ones.
func _merge(parent: Node3D) -> void:
	var by_material := {}
	for child in parent.get_children():
		if child is MeshInstance3D:
			var material: Material = child.material_override
			if not by_material.has(material):
				by_material[material] = SurfaceTool.new()
				by_material[material].begin(Mesh.PRIMITIVE_TRIANGLES)
			by_material[material].append_from(child.mesh, 0, child.transform)
			child.free()
	for material in by_material:
		_part(by_material[material].commit(), material, Vector3.ZERO, parent)


## A tyre with rounded shoulders, its axle along z.
func _tyre(width: float) -> ArrayMesh:
	var edge := width / 2
	var profile := [Vector2(0.34, -edge), Vector2(0.48, -edge),
		Vector2(0.53, -edge + 0.03), Vector2(WHEEL_RADIUS, -edge + 0.1),
		Vector2(WHEEL_RADIUS, edge - 0.1), Vector2(0.53, edge - 0.03),
		Vector2(0.48, edge), Vector2(0.34, edge)]
	var rings: Array[PackedVector3Array] = []
	for point: Vector2 in profile:
		var ring := PackedVector3Array()
		for i in 29:
			var turn := i * TAU / 28
			ring.append(Vector3(cos(turn) * point.x, sin(turn) * point.x, point.y))
		rings.append(ring)
	return _skin(rings)


## A smooth body through cross-sections of rounded rectangles.
func _loft(sections: Array) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	var ends := [sections[0]] + sections + [sections[-1]]
	for s in ends.size():
		var section: Array = ends[s]
		var shut := 0.02 if s == 0 or s == ends.size() - 1 else 1.0  # caps
		var middle: float = (section[2] + section[3]) / 2
		var high: float = (section[3] - section[2]) / 2
		var ring := PackedVector3Array()
		for i in SIDES + 1:
			var turn := i * TAU / SIDES
			var c := cos(turn)
			var d := sin(turn)
			ring.append(Vector3(section[0],
				middle + signf(d) * pow(absf(d), 0.6) * high * shut,
				signf(c) * pow(absf(c), 0.6) * section[1] * shut))
		rings.append(ring)
	return _skin(rings)


## Joins rings of equal length into a smooth surface.
func _skin(rings: Array[PackedVector3Array]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	for r in rings.size() - 1:
		for i in rings[r].size() - 1:
			for v in [rings[r][i], rings[r + 1][i], rings[r][i + 1],
					rings[r][i + 1], rings[r + 1][i], rings[r + 1][i + 1]]:
				surface.add_vertex(v)
	surface.index()
	surface.generate_normals()
	return surface.commit()


func _material(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = rough
	material.metallic = metal
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _part(mesh: Mesh, material: Material, at := Vector3.ZERO,
		parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _box(size: Vector3, material: Material, at: Vector3,
		parent: Node3D = self) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _part(box, material, at, parent)


## A round bar from `a` to `b`.
func _tube(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var rod := CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = a.distance_to(b)
	rod.radial_segments = 8
	rod.rings = 1
	var node := _part(rod, material, (a + b) / 2)
	var along := (b - a).normalized()
	node.basis = Basis(Quaternion(Vector3.UP, along))
