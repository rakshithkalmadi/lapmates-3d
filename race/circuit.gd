extends Node3D
## A daytime Grand Prix circuit built from a track: asphalt, kerbs, gravel,
## barriers, fences, pits, grandstands, trees and the start gantry. Everything
## is made here, so nothing is downloaded or licensed.

const Track = preload("res://game/track.gd")
const Space = preload("res://race/space.gd")
const RaceState = preload("res://game/race_state.gd")

## Rule units: kerbs lie inside the road's edge, the barrier stands on it.
const KERB := 13.0
const CROWD := [Color(0.85, 0.1, 0.1), Color(0.95, 0.95, 0.95),
	Color(0.1, 0.3, 0.8), Color(0.95, 0.75, 0.1), Color(0.15, 0.15, 0.18),
	Color(0.95, 0.45, 0.1)]

const NOISE := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
"""

var _lamps: Array[MeshInstance3D] = []
var _lamp_on: StandardMaterial3D
var _lamp_off: StandardMaterial3D


## A strip along `line`, its two sides `a` and `b` units to the side of it, at
## heights `a_height` and `b_height` metres. UV.x runs in metres along it.
static func ribbon(line: PackedVector2Array, a: float, b: float,
		a_height: float, b_height: float, closed := true) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := line.size()
	var pairs := count + 1 if closed else count
	var along := 0.0
	for i in pairs:
		var here := line[i % count]
		var before := line[(i + count - 1) % count] if closed else line[maxi(i - 1, 0)]
		var after := line[(i + 1) % count] if closed else line[mini(i + 1, count - 1)]
		var tangent := (after - before).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		if i > 0:
			along += here.distance_to(line[(i - 1) % count]) * Space.SCALE
		# A strip standing on one line faces sideways; a flat one faces up.
		var facing := Vector3(side.x, 0, side.y) if a == b else Vector3.UP
		for edge in [[a, a_height, 0.0], [b, b_height, 1.0]]:
			surface.set_normal(facing)
			surface.set_uv(Vector2(along, edge[2]))
			surface.add_vertex(Space.to_3d(here + side * edge[0], edge[1]))
	for i in pairs - 1:
		for corner in [0, 2, 1, 1, 2, 3]:
			surface.add_index(i * 2 + corner)
	return surface.commit()


## Which side of a bend is its outside: 1 or -1 on the ribbon's offsets.
static func _outside(track: Track, i: int) -> float:
	var bend := track.bends[i]
	var middle := bend.size() / 2
	var tangent := (bend[middle + 1] - bend[middle - 1]).normalized()
	var side := Vector2(-tangent.y, tangent.x)
	return 1.0 if side.dot(track.waypoints[i] - bend[middle]) > 0 else -1.0


static func _clear(track: Track, p: Vector2, by: float) -> bool:
	return p.distance_to(track.nearest(p)) >= Track.WIDTH / 2 + by


## Where the stacks of tyres stand, outside the corners.
static func tyre_stacks(track: Track) -> PackedVector2Array:
	var found := PackedVector2Array()
	for i in track.bends.size():
		var bend := track.bends[i]
		var out := _outside(track, i)
		for p in range(1, bend.size() - 1):
			var tangent := (bend[p + 1] - bend[p - 1]).normalized()
			var at := bend[p] + Vector2(-tangent.y, tangent.x) * out * 92
			if _clear(track, at, 6) \
					and (found.is_empty() or at.distance_to(found[-1]) > 8):
				found.append(at)
	return found


## Pit building and main grandstand beside the start straight, which every track
## shares, and a second stand beyond the far side of the road.
static func buildings(track: Track) -> Array[Rect2]:
	return [Rect2(470, 560, 660, 66), Rect2(430, 868, 740, 60),
		Rect2(430, track.bounds.position.y - 150, 740, 62)]


static func trees(track: Track) -> PackedVector2Array:
	var random := RandomNumberGenerator.new()
	random.seed = 11  # the same woods every time
	var found := PackedVector2Array()
	var area := track.bounds.grow(900)
	var stands := buildings(track)
	for x in range(int(area.position.x), int(area.end.x), 150):
		for y in range(int(area.position.y), int(area.end.y), 150):
			var at := Vector2(x, y) + Vector2(
				random.randf_range(-60, 60), random.randf_range(-60, 60))
			var gap := at.distance_to(track.nearest(at)) - Track.WIDTH / 2
			# Woods line the road; further off they thin out to nothing.
			if gap < 120 or gap > 750 or random.randf() < 0.35:
				continue
			if stands.any(func(stand: Rect2): return stand.grow(40).has_point(at)):
				continue
			found.append(at)
	return found


func build(track: Track) -> void:
	var half := Track.WIDTH / 2
	_ground()
	# Run-off gravel outside each corner, under everything else.
	var gravel := _shader(NOISE + """
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float grain = noise(world.xz * 3.0) * 0.5 + noise(world.xz * 0.4) * 0.5;
	ALBEDO = mix(vec3(0.42, 0.34, 0.22), vec3(0.66, 0.57, 0.40), grain);
	ROUGHNESS = 1.0;
}
""")
	for i in track.bends.size():
		var out := _outside(track, i)
		_add(ribbon(track.bends[i], out * half, out * (half + 75), -0.02, -0.02,
			false), gravel)
	_add(ribbon(track.centre, -half - 1, half + 1, 0, 0), _asphalt())
	# Red and white kerbs on both edges of every corner.
	var kerb := _shader("""
void fragment() {
	float red = step(0.5, fract(UV.x / 3.0));
	ALBEDO = mix(vec3(0.9), vec3(0.72, 0.03, 0.03), red);
	ROUGHNESS = 0.6;
}
""")
	for bend in track.bends:
		for side in [-1.0, 1.0]:
			_add(ribbon(bend, side * (half - KERB), side * half, 0.025, 0.025,
				false), kerb)
	_barriers(track)
	_tyres(track)
	var places := buildings(track)
	_pits(places[0])
	_stand(places[1], false)
	_stand(places[2], true)
	_woods(track)
	_boards()
	_gantry()
	show_lights(0)


## Lights this many of the five start lamps.
func show_lights(count: int) -> void:
	for i in _lamps.size():
		_lamps[i].material_override = _lamp_on if i / 2 < count else _lamp_off


func lights_shown() -> int:
	var lit := 0
	for i in range(0, _lamps.size(), 2):
		lit += int(_lamps[i].material_override == _lamp_on)
	return lit


func _ground() -> void:
	var plain := PlaneMesh.new()
	plain.size = Vector2(2400, 2400)
	_add(plain, _shader(NOISE + """
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float patchy = noise(world.xz * 0.09) * 0.6 + noise(world.xz * 1.7) * 0.4;
	float mown = step(0.5, fract(world.x / 14.0)) * 0.12;
	ALBEDO = mix(vec3(0.07, 0.17, 0.03), vec3(0.17, 0.33, 0.07), patchy)
		* (0.94 + mown);
	ROUGHNESS = 1.0;
}
"""), Vector3(0, -0.06, 0))


func _asphalt() -> ShaderMaterial:
	return _shader(NOISE + """
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float grain = noise(world.xz * 7.0) * 0.55 + noise(world.xz * 0.5) * 0.45;
	// Rubber laid down along the middle, where the cars run.
	float rubber = smoothstep(0.34, 0.05, abs(UV.y - 0.5));
	vec3 tar = mix(vec3(0.075), vec3(0.14), grain) * (1.0 - rubber * 0.3);
	float line = step(abs(abs(UV.y - 0.5) - 0.43), 0.005);
	ALBEDO = mix(tar, vec3(0.88), line);
	ROUGHNESS = 0.88 - rubber * 0.12;
}
""")


## Steel guard rails on both edges, with catch fencing beside the main straight.
func _barriers(track: Track) -> void:
	var rail := _shader("""
render_mode cull_disabled;
void fragment() {
	float beam = step(0.12, fract(UV.y * 3.0));
	float post = step(fract(UV.x / 4.0), 0.04);
	ALBEDO = mix(vec3(0.06), vec3(0.62, 0.65, 0.68), max(beam, post));
	METALLIC = 0.55;
	ROUGHNESS = 0.45;
}
""")
	var half := Track.WIDTH / 2
	for side in [-half - 1.5, half + 1.5]:
		_add(ribbon(track.centre, side, side, 0.0, 1.0), rail)
	var fence := _shader("""
render_mode cull_disabled;
void fragment() {
	vec2 cell = abs(fract(vec2(UV.x * 2.5, UV.y * 6.0)) - 0.5);
	float wire = step(0.44, max(cell.x, cell.y));
	float post = step(fract(UV.x / 6.0), 0.025);
	ALBEDO = vec3(0.35);
	ALPHA = max(wire * 0.55, post);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
""")
	var straight := PackedVector2Array([Vector2(450, 750), Vector2(1150, 750)])
	for side in [-half - 4, half + 4]:
		_add(ribbon(straight, side, side, 1.0, 3.6, false), fence)


func _tyres(track: Track) -> void:
	var stacks := tyre_stacks(track)
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.45
	tyre.bottom_radius = 0.45
	tyre.height = 0.3
	tyre.radial_segments = 10
	tyre.rings = 1
	var spots: Array[Transform3D] = []
	var colours: Array[Color] = []
	for i in stacks.size():
		for level in 3:
			spots.append(Transform3D(Basis(),
				Space.to_3d(stacks[i], 0.16 + level * 0.32)))
			var painted := level == 2
			colours.append(Color(0.03, 0.03, 0.03) if not painted
				else Color(0.75, 0.05, 0.05) if (i / 3) % 2 == 0
				else Color(0.92, 0.92, 0.92))
	_many(tyre, spots, colours)


func _pits(area: Rect2) -> void:
	var concrete := _plain(Color(0.78, 0.79, 0.8), 0.8)
	var glass := _plain(Color(0.07, 0.12, 0.18), 0.1, 0.9)
	var middle := area.get_center()
	var long := area.size.x * Space.SCALE
	_block(Vector3(long, 3.6, 5.2), concrete, Space.to_3d(middle, 1.8))
	_block(Vector3(long, 2.2, 4.6), glass, Space.to_3d(middle, 4.7))
	_block(Vector3(long + 1.5, 0.35, 6.6), concrete, Space.to_3d(middle, 6.0))
	# Ten garages facing the straight, in team colours.
	for i in 10:
		var x := area.position.x + 33 + i * (area.size.x - 66) / 9
		_block(Vector3(4.6, 2.4, 0.2), _plain(Color(0.05, 0.05, 0.06), 0.9),
			Space.to_3d(Vector2(x, area.end.y), 1.2))
		_block(Vector3(5.2, 0.55, 0.3), _plain(CROWD[(i / 2) % CROWD.size()], 0.5),
			Space.to_3d(Vector2(x, area.end.y + 1), 2.9))
	# The pit lane and the wall between it and the track.
	var lane := PackedVector2Array([Vector2(430, 645), Vector2(1170, 645)])
	_add(ribbon(lane, -17, 17, -0.015, -0.015, false),
		_plain(Color(0.16, 0.16, 0.17), 0.95))
	_block(Vector3(long, 0.8, 0.35), concrete,
		Space.to_3d(Vector2(middle.x, 664), 0.4))


## A stepped grandstand facing the track, full of people, under a roof.
func _stand(area: Rect2, faces_down: bool) -> void:
	var concrete := _plain(Color(0.55, 0.57, 0.6), 0.9)
	var long := area.size.x * Space.SCALE
	var deep := area.size.y * Space.SCALE
	var rows := 6
	var away := -1.0 if faces_down else 1.0  # y direction away from the road
	var front := area.end.y if faces_down else area.position.y
	var person := BoxMesh.new()
	person.size = Vector3(0.42, 0.7, 0.3)
	var spots: Array[Transform3D] = []
	var colours: Array[Color] = []
	var random := RandomNumberGenerator.new()
	random.seed = int(area.position.y) + 5
	for row in rows:
		var y := front + away * (row + 0.5) * area.size.y / rows
		var height := 0.7 + row * 0.75
		_block(Vector3(long, height, deep / rows), concrete,
			Space.to_3d(Vector2(area.get_center().x, y), height / 2))
		for seat in int(long / 0.75):
			if random.randf() < 0.18:
				continue
			spots.append(Transform3D(Basis(), Space.to_3d(
				Vector2(area.position.x + 5 + seat * 7.5, y), height + 0.35)))
			colours.append(CROWD[random.randi() % CROWD.size()])
	_many(person, spots, colours)
	var back := front + away * area.size.y
	_block(Vector3(long + 2, 0.25, deep + 1.5), _plain(Color(0.9, 0.9, 0.92), 0.6),
		Space.to_3d(Vector2(area.get_center().x, area.get_center().y + away * 4),
		8.4))
	for i in 7:
		var x := area.position.x + i * area.size.x / 6
		_block(Vector3(0.3, 8.4, 0.3), concrete,
			Space.to_3d(Vector2(x, back), 4.2))


func _woods(track: Track) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 2.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radius = 1.0
	crown.height = 2.0
	crown.radial_segments = 7
	crown.rings = 4
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var greens: Array[Color] = []
	var browns: Array[Color] = []
	for at in trees(track):
		var size := random.randf_range(1.4, 2.8)
		trunks.append(Transform3D(Basis(), Space.to_3d(at, 1.0)))
		browns.append(Color(0.2, 0.13, 0.08))
		for blob in 2:
			var lift := 2.0 + size * (0.6 + blob * 0.8)
			var width := size * (1.0 - blob * 0.3)
			crowns.append(Transform3D(
				Basis.from_scale(Vector3(width, width * 0.95, width)),
				Space.to_3d(at, lift)))
			greens.append(Color(0.06, 0.2, 0.05).lerp(Color(0.18, 0.34, 0.08),
				random.randf()))
	_many(trunk, trunks, browns)
	_many(crown, crowns, greens)


## Marker boards along the straights carrying the game's own name.
func _boards() -> void:
	for spot in [[Vector2(250, 836), 0.0], [Vector2(1340, 836), 0.0],
			[Vector2(-150, 836), 0.0], [Vector2(1750, 836), 0.0]]:
		var at: Vector2 = spot[0]
		_block(Vector3(11, 1.5, 0.25), _plain(Color(0.04, 0.05, 0.09), 0.6),
			Space.to_3d(at, 1.9))
		var text := Label3D.new()
		text.text = "LAPMATES"
		text.font_size = 160
		text.pixel_size = 0.0075
		text.modulate = Color.WHITE
		text.position = Space.to_3d(at, 1.9) \
			+ Basis(Vector3.UP, spot[1] + PI) * Vector3(0, 0, 0.16)
		text.rotation.y = spot[1] + PI
		add_child(text)


## The start gantry: a steel span over the line carrying five pairs of lamps.
func _gantry() -> void:
	var steel := _plain(Color(0.12, 0.13, 0.15), 0.4, 0.8)
	var over := Vector2(830, 750)
	for side in [-1, 1]:
		_block(Vector3(0.5, 7.4, 0.5), steel,
			Space.to_3d(over + Vector2(0, side * (Track.WIDTH / 2 + 7)), 3.7))
	var width := (Track.WIDTH + 20) * Space.SCALE
	_block(Vector3(0.4, 0.25, width), steel, Space.to_3d(over, 7.4))
	_block(Vector3(0.4, 0.25, width), steel, Space.to_3d(over, 6.2))
	_block(Vector3(0.5, 1.5, 7.2), _plain(Color(0.015, 0.015, 0.02), 0.7),
		Space.to_3d(over, 6.8))
	_lamp_on = StandardMaterial3D.new()
	_lamp_on.albedo_color = Color(1, 0.04, 0.02)
	_lamp_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_off = _plain(Color(0.12, 0.02, 0.02), 0.5)
	var bulb := SphereMesh.new()
	bulb.radius = 0.27
	bulb.height = 0.54
	for column in 5:
		for row in 2:
			_lamps.append(_add(bulb, _lamp_off, Space.to_3d(over, 7.15 - row * 0.7)
				+ Vector3(-0.27, 0, (column - 2) * 1.35)))
	# The line itself, chequered, and a mark for each grid slot.
	var line := PlaneMesh.new()
	line.size = Vector2(2.4, Track.WIDTH * Space.SCALE)
	_add(line, _shader("""
void fragment() {
	float tile = mod(floor(UV.x * 3.0) + floor(UV.y * 20.0), 2.0);
	ALBEDO = mix(vec3(0.03), vec3(0.92), tile);
}
"""), Space.to_3d(Vector2(800, 750), 0.01))
	var paint := _plain(Color(0.9, 0.9, 0.9), 0.7)
	for slot: Vector2 in RaceState.GRID:
		_block(Vector3(0.18, 0.01, 4.0), paint,
			Space.to_3d(slot + Vector2(31, 0), 0.012))


func _add(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)
	return node


func _block(size: Vector3, material: Material, at: Vector3) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add(box, material, at)


## Many copies of one mesh, drawn in one go, each with its own colour.
func _many(mesh: Mesh, spots: Array[Transform3D], colours: Array[Color]) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
		many.set_instance_color(i, colours[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	node.material_override = material
	# Hundreds of small things; their shadows cost more than they show.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static func _plain(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = rough
	material.metallic = metal
	return material


static func _shader(body: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type spatial;\n" + body
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


## A bright day: blue sky with cloud, a sun that casts shadows and a light haze.
static func daylight() -> WorldEnvironment:
	var shader := Shader.new()
	shader.code = "shader_type sky;\n" + NOISE + """
void sky() {
	float height = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 colour = mix(vec3(0.66, 0.77, 0.88), vec3(0.16, 0.36, 0.70),
		pow(height, 0.55));
	vec2 spot = EYEDIR.xz / (EYEDIR.y + 0.18) * 1.4;
	float puff = noise(spot) * 0.55 + noise(spot * 2.7) * 0.3
		+ noise(spot * 7.0) * 0.15;
	colour = mix(colour, vec3(0.96), smoothstep(0.52, 0.78, puff)
		* smoothstep(0.02, 0.22, EYEDIR.y));
	if (EYEDIR.y < 0.0) colour = vec3(0.30, 0.34, 0.28);
	if (LIGHT0_ENABLED) {
		colour += LIGHT0_COLOR
			* pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 900.0) * 3.0;
	}
	COLOR = colour;
}
"""
	var sky_material := ShaderMaterial.new()
	sky_material.shader = shader
	var sky := Sky.new()
	sky.sky_material = sky_material
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	settings.ambient_light_energy = 0.85
	settings.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	settings.tonemap_white = 1.4
	settings.fog_enabled = true
	settings.fog_light_color = Color(0.68, 0.76, 0.84)
	settings.fog_density = 0.0016
	settings.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = settings
	return node
