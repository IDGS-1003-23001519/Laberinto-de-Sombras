extends Node3D

const PlayerScene := preload("res://scenes/Jugador.tscn")
const ZombieScene := preload("res://scenes/Zombi.tscn")
const PICKUP_SCENES := {
	"coin": preload("res://scenes/objetos/Ficha.tscn"),
	"bat": preload("res://scenes/objetos/Bateria.tscn"),
	"ammo": preload("res://scenes/objetos/Municion.tscn"),
	"med": preload("res://scenes/objetos/Botiquin.tscn"),
}

const C := 3.0     
const H := 3.2     
const T := 0.35    
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # N E S W

var N := 15
var cfg: Dictionary
var walls := PackedInt32Array()
var world: Node3D
var player
var zombies: Array = []
var coin_nodes: Array = []
var spinners: Array = []

var coins := 0
var coins_total := 10
var door: StaticBody3D
var door_cs: CollisionShape3D
var lamp_mat: StandardMaterial3D
var door_open := false
var field_player := PackedInt32Array()
var field_cell := Vector2i(-1, -1)
var level_time := 0.0
var finished := false
var hint_cd := 0.0
var heartbeat_t := 0.0
var msg_t := 0.0
var spin_t := 0.0
var pause_open := false
var warned := {"ammo": false, "bat": false, "hp": false, "brute": false}

# Interfaz
var hud: Dictionary = {}
var flash_rect: ColorRect
var overlay: Control
var ov_title: Label
var ov_body: Label
var ov_buttons: VBoxContainer
var ov_vol_box: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Interfaz/EstructuraEditor.free()
	cfg = Globales.LEVELS[Globales.level - 1].duplicate()

	N = 15
	cfg["n"] = 15
	walls = PackedInt32Array([11, 9, 3, 13, 5, 1, 5, 5, 3, 9, 5, 5, 5, 5, 3, 12, 6, 10, 9, 5, 4, 3, 9, 6, 14, 9, 5, 5, 5, 2, 9, 5, 6, 10, 9, 5, 4, 6, 9, 3, 12, 5, 3, 9, 6, 12, 3, 13, 2, 10, 13, 1, 5, 6, 10, 9, 5, 6, 12, 3, 11, 10, 9, 6, 12, 5, 6, 11, 9, 6, 10, 9, 5, 7, 10, 10, 12, 4, 5, 5, 1, 1, 0, 6, 9, 0, 2, 9, 5, 6, 8, 3, 13, 1, 5, 2, 10, 8, 3, 14, 10, 12, 4, 5, 3, 10, 12, 5, 6, 9, 2, 10, 10, 12, 3, 12, 5, 3, 11, 10, 10, 9, 3, 11, 10, 12, 6, 8, 7, 10, 9, 1, 6, 8, 6, 8, 6, 10, 12, 4, 5, 1, 4, 1, 6, 10, 8, 3, 10, 11, 10, 9, 6, 9, 3, 13, 2, 9, 6, 11, 8, 6, 10, 12, 2, 10, 12, 3, 10, 12, 3, 10, 12, 3, 8, 6, 11, 12, 3, 10, 10, 11, 10, 10, 11, 10, 12, 7, 10, 12, 5, 4, 3, 12, 2, 12, 2, 12, 6, 10, 12, 3, 9, 6, 9, 5, 3, 12, 3, 10, 13, 4, 5, 5, 4, 7, 12, 4, 5, 6, 13, 4, 5, 4, 6])
	world = $Mundo
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Mundo/Laberinto/EntornoMundo.environment.ambient_light_energy = float(cfg["amb"])
	player = $Mundo/Jugador
	player.game = self
	player.flicker_enabled = bool(cfg["flicker"])	
	if walls[0] & 2 == 0:
		player.rotation.y = -PI / 2.0
	elif walls[0] & 4 == 0:
		player.rotation.y = PI
	door = $Mundo/Laberinto/Salida/Puerta
	door_cs = $Mundo/Laberinto/Salida/Puerta/CollisionShape3D
	lamp_mat = $Mundo/Laberinto/Salida/Puerta/LuzIndicadora.get_surface_override_material(0) as StandardMaterial3D
	$Mundo/Laberinto/Salida/AreaSalida.body_entered.connect(_on_exit_entered)
	_build_player_connections()
	_spawn_items()
	_spawn_zombies()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EfectosSonido.start_ambient(-6.0)
	_msg("Capitán Mendoza", "Diez fichas, sargento. Ni una menos.")


func _build_player_connections() -> void:
	player.died.connect(_on_player_died)
	player.damaged.connect(_on_player_damaged)
	field_cell = cell_of(player.position)
	field_player = bfs_field(field_cell)


# ================================================================= laberinto
func _in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x / C)), 0, N - 1), clampi(int(floor(p.z / C)), 0, N - 1))


func center_of(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * C, 0.0, (c.y + 0.5) * C)


func bfs_field(target: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(N * N)
	dist.fill(-1)
	var q: Array[Vector2i] = [target]
	dist[target.y * N + target.x] = 0
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		var cd := dist[c.y * N + c.x]
		for k in 4:
			if walls[c.y * N + c.x] & (1 << k) != 0:
				continue
			var nb := c + DIRS[k]
			if not _in(nb):
				continue
			var i := nb.y * N + nb.x
			if dist[i] == -1:
				dist[i] = cd + 1
				q.append(nb)
	return dist


func next_toward(from_cell: Vector2i, field: PackedInt32Array) -> Vector2i:
	var best := from_cell
	var bd := field[from_cell.y * N + from_cell.x]
	for k in 4:
		if walls[from_cell.y * N + from_cell.x] & (1 << k) != 0:
			continue
		var nb := from_cell + DIRS[k]
		if not _in(nb):
			continue
		var d := field[nb.y * N + nb.x]
		if d != -1 and d < bd:
			bd = d
			best = nb
	return best


func random_cell_near(c: Vector2i, r: int) -> Vector2i:
	for i in 20:
		var n := c + Vector2i(randi_range(-r, r), randi_range(-r, r))
		if _in(n) and n != c:
			return n
	return c


# ================================================================= escenario
func _open_door() -> void:
	if door_open:
		return
	door_open = true
	EfectosSonido.play("door")
	lamp_mat.albedo_color = Color(0.2, 1.0, 0.3)
	lamp_mat.emission = Color(0.2, 1.0, 0.3)
	var tw := door.create_tween()
	tw.tween_property(door, "position:y", -H, 1.6)
	tw.tween_callback(func(): door_cs.set_deferred("disabled", true))


# ================================================================= entidades
func _candidates(min_dist: int) -> Array:
	var f := bfs_field(Vector2i(0, 0))
	var out: Array = []
	for y in N:
		for x in N:
			if f[y * N + x] >= min_dist and not (x == N - 1 and y == N - 1):
				out.append([Vector2i(x, y), f[y * N + x]])
	out.shuffle()
	return out


func _spawn_items() -> void:
	var cands := _candidates(3)
	var idx := 0
	for i in coins_total:
		_make_pickup("coin", cands[idx][0])
		idx += 1
	for i in int(cfg["bat"]):
		_make_pickup("bat", cands[idx][0])
		idx += 1
	for i in int(cfg["ammo"]):
		_make_pickup("ammo", cands[idx][0])
		idx += 1
	# botiquin en una zona lejana (mas peligrosa)
	var far := cands.duplicate()
	far.sort_custom(func(a, b): return a[1] > b[1])
	var pick: int = randi() % maxi(1, far.size() / 5)
	_make_pickup("med", far[pick][0])


func _make_pickup(kind: String, cell: Vector2i) -> void:
	var escena: PackedScene = PICKUP_SCENES[kind]
	var objeto: Area3D = escena.instantiate()
	objeto.position = center_of(cell)
	$Mundo/Objetos.add_child(objeto)
	var giro: Node3D = objeto.get_node("Giro")
	spinners.append(giro)
	if kind == "coin":
		coin_nodes.append(objeto)
	objeto.body_entered.connect(_on_pickup.bind(objeto, kind))

func _on_pickup(body: Node3D, a: Area3D, kind: String) -> void:
	if body != player or a.is_queued_for_deletion():
		return
	match kind:
		"coin":
			coins += 1
			Globales.score += 100
			EfectosSonido.play("coin")
			coin_nodes.erase(a)
			alert_noise(player.global_position, 9999.0, 8.0)   # la campanilla alerta a todos
			if coins == 1:
				_msg("Leslie", "Una menos... y ya me escucharon.")
			elif coins == 5:
				_msg("Capitán Mendoza", "Vas a la mitad. Se están acercando, mantén la calma.")
			elif coins == 9:
				_msg("Leslie", "Solo una más.")
			elif coins >= coins_total:
				_msg("Capitán Mendoza", "Las puertas están abriendo. ¡Corra!")
				_open_door()
		"bat":
			player.battery = minf(100.0, player.battery + 50.0)
			EfectosSonido.play("pickup")
			_msg("Leslie", "Batería recargada.")
		"ammo":
			player.ammo_reserve = mini(player.MAX_RESERVE, player.ammo_reserve + 12)
			EfectosSonido.play("pickup")
			warned["ammo"] = false
			_msg("Leslie", "Munición.")
		"med":
			player.health = minf(100.0, player.health + 40.0)
			EfectosSonido.play("pickup")
			_msg("Leslie", "Botiquín. Mejor.")
	a.queue_free()


func _spawn_zombies() -> void:
	var cands := _candidates(8)
	if cands.size() < 8:
		cands = _candidates(4)
	var idx := 0
	var plan: Array[String] = []
	for i in int(cfg["w"]):
		plan.append("walker")
	for i in int(cfg["r"]):
		plan.append("runner")
	for i in int(cfg["b"]):
		plan.append("brute")
	for kind in plan:
		var z = ZombieScene.instantiate()
		z.kind = kind
		z.game = self
		z.player = player
		z.position = center_of(cands[idx % cands.size()][0])
		idx += 1
		$Mundo/Enemigos.add_child(z)
		zombies.append(z)


func alert_noise(pos: Vector3, radius: float, seconds: float) -> void:
	for z in zombies:
		if is_instance_valid(z) and not z.dead and z.global_position.distance_to(pos) <= radius:
			z.alert(seconds)


func on_zombie_killed(kind: String) -> void:
	Globales.score += 500 if kind == "brute" else 50


# ================================================================= Interfaz
func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _bar(parent: Node, title: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	var l := _label(title, 15, Color(0.85, 0.85, 0.88))
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var b := ProgressBar.new()
	b.max_value = 100.0
	b.value = 100.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(170, 14)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.6)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	row.add_child(b)
	parent.add_child(row)
	return b


func _build_hud() -> void:
	var layer: CanvasLayer = $Interfaz
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# vineta oscura
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.5, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.8)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	var vig := TextureRect.new()
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.8, 0, 0, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# arriba izquierda
	var tl := VBoxContainer.new()
	tl.position = Vector2(20, 14)
	root.add_child(tl)
	hud["coins"] = _label("", 30, Color(1.0, 0.82, 0.25))
	hud["level"] = _label("", 16, Color(0.7, 0.72, 0.8))
	hud["lives"] = _label("", 16, Color(0.9, 0.4, 0.4))
	hud["score"] = _label("", 16, Color(0.85, 0.85, 0.88))
	for k in ["coins", "level", "lives", "score"]:
		tl.add_child(hud[k])

	# abajo izquierda: barras
	var bl := VBoxContainer.new()
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_left = 20
	bl.offset_top = -100
	bl.offset_bottom = -18
	bl.offset_right = 320
	root.add_child(bl)
	hud["hp"] = _bar(bl, "VIDA", Color(0.8, 0.12, 0.12))
	hud["st"] = _bar(bl, "RESISTENCIA", Color(0.85, 0.75, 0.2))
	hud["bt"] = _bar(bl, "LINTERNA", Color(0.3, 0.6, 0.9))

	# abajo derecha: municion
	hud["ammo"] = _label("", 28, Color(0.9, 0.9, 0.92))
	hud["ammo"].anchor_left = 1.0
	hud["ammo"].anchor_right = 1.0
	hud["ammo"].anchor_top = 1.0
	hud["ammo"].anchor_bottom = 1.0
	hud["ammo"].offset_left = -360
	hud["ammo"].offset_right = -24
	hud["ammo"].offset_top = -60
	hud["ammo"].offset_bottom = -16
	hud["ammo"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(hud["ammo"])

	# mensajes de radio
	hud["msg"] = _label("", 22, Color(0.75, 0.88, 1.0))
	hud["msg"].anchor_left = 0.1
	hud["msg"].anchor_right = 0.9
	hud["msg"].anchor_top = 1.0
	hud["msg"].anchor_bottom = 1.0
	hud["msg"].offset_top = -130
	hud["msg"].offset_bottom = -90
	hud["msg"].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hud["msg"])

	# mira
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.7)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -2
	dot.offset_right = 2
	dot.offset_top = -2
	dot.offset_bottom = 2
	root.add_child(dot)

	# overlay (pausa / fin de nivel / game over)
	overlay = Control.new()
	overlay.visible = false
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	overlay.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	cc.add_child(box)
	ov_title = _label("", 48, Color(0.8, 0.12, 0.12))
	ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ov_title)
	ov_body = _label("", 20, Color(0.85, 0.85, 0.9))
	ov_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov_body.custom_minimum_size = Vector2(560, 0)
	box.add_child(ov_body)
	ov_vol_box = VBoxContainer.new()
	var vl := _label("Volumen: %d%%" % int(Globales.volume * 100.0), 18, Color(0.85, 0.85, 0.9))
	ov_vol_box.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Globales.volume
	sl.custom_minimum_size = Vector2(320, 26)
	sl.value_changed.connect(func(v: float):
		Globales.volume = v
		Globales.apply_settings()
		Globales.save_settings()
		vl.text = "Volumen: %d%%" % int(v * 100.0))
	ov_vol_box.add_child(sl)
	box.add_child(ov_vol_box)
	ov_buttons = VBoxContainer.new()
	ov_buttons.add_theme_constant_override("separation", 8)
	ov_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ov_buttons)


func _msg(who: String, text: String) -> void:
	var l: Label = hud["msg"]
	l.text = "%s: \"%s\"" % [who, text]
	l.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0) if who != "Leslie" else Color(1.0, 0.92, 0.8))
	msg_t = 4.5


func _show_overlay(title: String, body: String, buttons: Array, with_volume: bool = false) -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ov_title.text = title
	ov_body.text = body
	for c in ov_buttons.get_children():
		ov_buttons.remove_child(c)
		c.queue_free()
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		Globales.style_button(btn)
		btn.pressed.connect(b[1])
		ov_buttons.add_child(btn)
	ov_vol_box.visible = with_volume
	overlay.visible = true


func _resume() -> void:
	pause_open = false
	overlay.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_pause() -> void:
	if finished:
		return
	if pause_open:
		_resume()
	else:
		pause_open = true
		_show_overlay("PAUSA", "Los infectados esperan...", [
			["CONTINUAR", _resume],
			["REINICIAR NIVEL", _retry],
			["MENÚ PRINCIPAL", Globales.go_menu],
		], true)


func _retry() -> void:
	Globales.start_level_scene(Globales.level)


func _restart_all() -> void:
	Globales.new_game(Globales.level)


func _next_level() -> void:
	Globales.start_level_scene(Globales.level + 1)


# ================================================================= eventos
func _on_player_damaged() -> void:
	flash_rect.color = Color(0.8, 0, 0, 0.45)
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.4)


func _on_player_died() -> void:
	if finished:
		return
	finished = true
	Globales.lives -= 1
	await get_tree().create_timer(1.6).timeout
	if Globales.lives > 0:
		_show_overlay("HAS CAÍDO", "Te quedan %d vidas.\nEl nivel se reinicia." % Globales.lives, [["REINTENTAR", _retry], ["MENÚ PRINCIPAL", Globales.go_menu]])
	else:
		_show_overlay("GAME OVER", "Te quedaste sin vidas.\nPuntaje final: %d" % Globales.score, [["REINICIAR PARTIDA", _restart_all], ["MENÚ PRINCIPAL", Globales.go_menu]])


func _on_exit_entered(body: Node3D) -> void:
	if body != player or not door_open or finished:
		return
	finished = true
	var bonus := maxi(0, 1000 - int(level_time * 2.0))
	Globales.score += bonus
	var mins := int(level_time) / 60
	var secs := int(level_time) % 60
	var stats := "Fichas: %d/%d   ·   Tiempo: %d:%02d\nBono de tiempo: +%d   ·   Puntaje total: %d" % [coins, coins_total, mins, secs, bonus, Globales.score]
	EfectosSonido.play("pickup")
	if Globales.level < Globales.LEVELS.size():
		_show_overlay("NIVEL COMPLETADO", stats + "\n\nSiguiente nivel: más zombis.", [["SIGUIENTE NIVEL", _next_level], ["MENÚ PRINCIPAL", Globales.go_menu]])
	else:
		_show_overlay("¡ESCAPASTE!", "Leslie observa en una mesa la muestra original del brote. Duda un instante, la arroja al suelo y la destruye. Sube corriendo la rampa mientras sale el sol.\n\n\"Se acabó.\"\n\nContinuará...\n\n" + stats, [["MENÚ PRINCIPAL", Globales.go_menu]])


func _dir_text(target: Vector3) -> String:
	var l: Vector3 = player.global_transform.affine_inverse() * target
	var d := int(Vector2(l.x, l.z).length())
	var side := ""
	if absf(l.x) > absf(l.z):
		side = "a su derecha" if l.x > 0.0 else "a su izquierda"
	else:
		side = "al frente" if l.z < 0.0 else "a su espalda"
	return "%s, a unos %d metros" % [side, d]


func _radio_hint() -> void:
	if hint_cd > 0.0:
		_msg("Capitán Mendoza", "Dame unos segundos, sargento...")
		return
	hint_cd = 20.0
	if coins >= coins_total:
		_msg("Capitán Mendoza", "La salida está " + _dir_text(door.global_position))
		return
	var best: Node3D = null
	var bd := INF
	for c in coin_nodes:
		if is_instance_valid(c):
			var dd: float = c.global_position.distance_to(player.global_position)
			if dd < bd:
				bd = dd
				best = c
	if best != null:
		_msg("Capitán Mendoza", "Detecto una ficha " + _dir_text(best.global_position))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif event.is_action_pressed("interact") and not get_tree().paused and not finished:
		_radio_hint()


func _physics_process(_delta: float) -> void:
	if get_tree().paused or finished:
		return
	var pc := cell_of(player.global_position)
	if pc != field_cell:
		field_cell = pc
		field_player = bfs_field(pc)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not finished:
		level_time += delta
	hint_cd = maxf(hint_cd - delta, 0.0)

	# Interfaz
	hud["coins"].text = "FICHAS  %d / %d" % [coins, coins_total]
	hud["level"].text = "NIVEL %d  ·  %s" % [Globales.level, cfg["name"]]
	hud["lives"].text = "VIDAS: %d" % Globales.lives
	hud["score"].text = "PUNTOS: %d" % Globales.score
	hud["hp"].value = player.health
	hud["st"].value = player.stamina
	hud["bt"].value = player.battery
	var ammo_txt := "MUNICIÓN  %d / %d" % [player.ammo_mag, player.ammo_reserve]
	if player.reloading:
		ammo_txt += "  (recargando)"
	hud["ammo"].text = ammo_txt
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			hud["msg"].text = ""

	# monedas y objetos giran
	spin_t += delta
	for s in spinners:
		if is_instance_valid(s):
			s.rotation.y += delta * 2.0
			s.position.y = 1.0 + sin(spin_t * 2.0) * 0.08

	# avisos 
	var total_ammo: int = player.ammo_mag + player.ammo_reserve
	if not warned["ammo"] and total_ammo <= 6:
		warned["ammo"] = true
		_msg("Leslie", "Debo guardar las balas...")
	if not warned["bat"] and player.battery < 20.0:
		warned["bat"] = true
		_msg("Leslie", "La linterna se apaga... no ahora.")
	if player.battery > 40.0:
		warned["bat"] = false
	if not warned["hp"] and player.health < 30.0:
		warned["hp"] = true
		_msg("Leslie", "Aguanta... aguanta.")
	if player.health > 50.0:
		warned["hp"] = false

	# latidos segun el zombi mas cercano
	var nearest := INF
	for z in zombies:
		if is_instance_valid(z) and not z.dead:
			var d: float = z.global_position.distance_to(player.global_position)
			nearest = minf(nearest, d)
			if not warned["brute"] and z.kind == "brute" and d < 22.0:
				warned["brute"] = true
				_msg("Capitán Mendoza", "Eso no es un infectado normal. Sargento, no se enfrente, ¡huya!")
	if nearest < 12.0 and not player.dead:
		heartbeat_t -= delta
		if heartbeat_t <= 0.0:
			EfectosSonido.play("heartbeat", lerpf(-2.0, -12.0, nearest / 12.0))
			heartbeat_t = lerpf(0.45, 1.1, nearest / 12.0)
