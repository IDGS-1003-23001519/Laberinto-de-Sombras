extends Node
const SAVE_PATH := "user://settings.cfg"

const LEVELS := [
	{"name": "Sector de Ingreso", "n": 15, "w": 2, "r": 0, "b": 0, "amb": 0.45, "flicker": false, "bat": 1, "ammo": 3},
	{"name": "Almacenes", "n": 20, "w": 4, "r": 0, "b": 0, "amb": 0.35, "flicker": false, "bat": 2, "ammo": 3},
	{"name": "Dormitorios", "n": 25, "w": 3, "r": 2, "b": 0, "amb": 0.22, "flicker": false, "bat": 2, "ammo": 3},
	{"name": "Cuarentena", "n": 30, "w": 4, "r": 3, "b": 0, "amb": 0.16, "flicker": true, "bat": 3, "ammo": 2},
	{"name": "Laboratorio", "n": 35, "w": 5, "r": 2, "b": 1, "amb": 0.07, "flicker": true, "bat": 3, "ammo": 2},
]

var level := 1
var lives := 3
var score := 0
var volume := 0.8
var window_mode := 1  

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()
	load_settings()
	apply_settings()


# ---------------------------------------------------------------- entradas
func _add_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	InputMap.action_add_event(action, e)

func _setup_inputs() -> void:
	_add_key("forward", KEY_W)
	_add_key("back", KEY_S)
	_add_key("left", KEY_A)
	_add_key("right", KEY_D)
	_add_key("sprint", KEY_SHIFT)
	_add_key("reload", KEY_R)
	_add_key("flashlight", KEY_F)
	_add_key("interact", KEY_E)
	_add_key("pause", KEY_ESCAPE)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("fire", m)

# ---------------------------------------------------------------- ajustes
func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	match window_mode:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:
			_set_windowed(Vector2i(1280, 720))
		2:
			_set_windowed(Vector2i(960, 540))

func _set_windowed(sz: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(sz)
	var screen := DisplayServer.screen_get_size()
	DisplayServer.window_set_position((screen - sz) / 2)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ajustes", "volumen", volume)
	cf.set_value("ajustes", "pantalla", window_mode)
	cf.save(SAVE_PATH)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		volume = float(cf.get_value("ajustes", "volumen", 0.8))
		window_mode = int(cf.get_value("ajustes", "pantalla", 1))

# ---------------------------------------------------------------- flujo
func new_game(start_level: int = 1) -> void:
	lives = 3
	score = 0
	start_level_scene(start_level)

func start_level_scene(n: int) -> void:
	level = clampi(n, 1, LEVELS.size())
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/Juego.tscn")

func go_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/Menu.tscn")

# ---------------------------------------------------------------- utilidades 3D / UI
func make_mat(color: Color, emissive: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	return m

func box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func sphere(parent: Node, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func style_button(b: Button, font_size: int = 22) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.08, 0.08, 0.1, 0.9)
	n.border_color = Color(0.65, 0.1, 0.1)
	n.border_width_left = 4
	n.content_margin_left = 22
	n.content_margin_right = 22
	n.content_margin_top = 9
	n.content_margin_bottom = 9
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.32, 0.05, 0.06, 0.95)
	h.border_width_left = 10
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", n)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.82, 0.82, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.custom_minimum_size = Vector2(320, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
