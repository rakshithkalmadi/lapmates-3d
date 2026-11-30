extends SubViewportContainer
## The player's car on a slowly turning stand, for the menu and the garage.

const CarModel = preload("res://race/car_model.gd")
const Profile = preload("res://game/profile.gd")
const Motion = preload("res://ui/motion.gd")

## The phone asks for less movement, so the stand does not turn.
var calm := Motion.reduced()

var _view := SubViewport.new()
var _stand := Node3D.new()
var _car: CarModel
## What is on the stand: paint, design, engine and tyres.
var showing: Array = []


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(200, 150)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	# A dim studio rather than open sky, so the car stands out.
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color(0.13, 0.14, 0.18)
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color(0.75, 0.78, 0.9)
	studio.ambient_light_energy = 0.7
	studio.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var air := WorldEnvironment.new()
	air.environment = studio
	_view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.light_energy = 1.2
	_view.add_child(sun)
	var floor_disc := CylinderMesh.new()
	floor_disc.top_radius = 3.9
	floor_disc.bottom_radius = 3.9
	floor_disc.height = 0.12
	var ground := MeshInstance3D.new()
	ground.mesh = floor_disc
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.11, 0.13)
	dark.metallic = 0.3
	dark.roughness = 0.35
	ground.material_override = dark
	ground.position.y = -0.07
	_view.add_child(ground)
	_view.add_child(_stand)
	var camera := Camera3D.new()
	camera.fov = 42
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, -3.1, -7.6)),
		Vector3(0, 3.6, 7.6))
	_view.add_child(camera)
	_stand.rotation.y = -0.65


func show_car(paint: int, design: int, engine: int, tyres: int) -> void:
	var wanted := [paint, design, engine, tyres]
	if wanted == showing:
		return
	showing = wanted
	if _car != null:
		_car.free()
	_car = CarModel.new()
	_car.build(Profile.PAINTS[paint][1], Color(0.95, 0.95, 0.95), design, engine,
		tyres)
	_stand.add_child(_car)


func _process(delta: float) -> void:
	if not calm:
		_stand.rotation.y = fmod(_stand.rotation.y + delta * 0.45, TAU)
