extends CharacterBody3D

@export_enum("walker", "runner", "brute") var kind := "walker"
var game
var player

var speed := 1.5
var hp := 100.0
var dmg := 10.0
var atk_rate := 1.2
var atk_cd := 0.0
var alert_t := 0.0
var wander_cell := Vector2i(-1, -1)
var wander_field := PackedInt32Array()
var wait_t := 0.0
var dead := false
var t := 0.0
var groan_t := 3.0

var model: Node3D
var arm_l: Node3D
var arm_r: Node3D
var groan: AudioStreamPlayer3D
var body_mat: StandardMaterial3D
var base_color := Color(0.6, 0.6, 0.55)

func _ready() -> void:
	collision_layer = 4   # zombis
	collision_mask = 1    # paredes
	match kind:
		"walker":
			speed = 1.5
			hp = 100.0
			dmg = 10.0
			base_color = Color(0.62, 0.64, 0.6)
		"runner":
			speed = 4.5
			hp = 70.0
			dmg = 12.0
			atk_rate = 0.9
			base_color = Color(0.3, 0.32, 0.22)
		"brute":
			speed = 1.2
			hp = 350.0
			dmg = 35.0
			atk_rate = 1.8
			base_color = Color(0.28, 0.28, 0.32)

	model = $Modelo
	arm_l = $Modelo/PivoteBrazoIzquierdo
	arm_r = $Modelo/PivoteBrazoDerecho
	groan = $AudioGruñido
	body_mat = $Modelo/Torso.get_surface_override_material(0).duplicate() as StandardMaterial3D
	$Modelo/Torso.set_surface_override_material(0, body_mat)
	body_mat.albedo_color = base_color
	if kind == "brute":
		model.scale = Vector3(1.5, 1.5, 1.5)
	groan.stream = EfectosSonido.streams["groan"]
	groan.unit_size = 5.0
	groan.max_distance = 28.0
	groan.volume_db = -3.0
	groan.pitch_scale = 0.6 if kind == "brute" else randf_range(0.85, 1.1)
	groan_t = randf_range(2.0, 6.0)

func alert(seconds: float) -> void:
	alert_t = maxf(alert_t, seconds)

func _can_detect(dist: float) -> bool:
	var r: float = 6.0 + float(game.coins) * 0.8
	if player.flashlight_on:
		r += 4.0
	if player.running:
		r += 4.0
	if not player.flashlight_on and not player.moving:
		r = 1.5 if kind == "runner" else 2.0
	if dist > r:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), player.global_position + Vector3(0, 1.2, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _wander(delta: float) -> Vector3:
	if wait_t > 0.0:
		wait_t -= delta
		return Vector3.ZERO
	var my_cell: Vector2i = game.cell_of(global_position)
	if wander_cell == Vector2i(-1, -1):
		wander_cell = game.random_cell_near(my_cell, 6)
		wander_field = game.bfs_field(wander_cell)
	elif my_cell == wander_cell:
		wait_t = randf_range(1.5, 4.0)
		wander_cell = Vector2i(-1, -1)
		return Vector3.ZERO
	var nxt: Vector2i = game.next_toward(my_cell, wander_field)
	return game.center_of(nxt) - global_position

func _physics_process(delta: float) -> void:
	if dead or player == null:
		return
	t += delta
	atk_cd -= delta
	var calm: bool = kind == "runner" and not player.flashlight_on and not player.moving
	alert_t = maxf(alert_t - delta * (3.0 if calm else 1.0), 0.0)

	var dist := global_position.distance_to(player.global_position)
	if not player.dead and _can_detect(dist):
		alert_t = maxf(alert_t, 3.0)

	var chasing: bool = alert_t > 0.0 and not player.dead
	var target_dir := Vector3.ZERO
	var spd := speed
	if chasing:
		wander_cell = Vector2i(-1, -1)
		spd = speed * (1.0 + 0.04 * game.coins)   # cada ficha los vuelve mas decididos
		var my_cell: Vector2i = game.cell_of(global_position)
		var pcell: Vector2i = game.cell_of(player.global_position)
		if my_cell == pcell:
			target_dir = player.global_position - global_position
		else:
			target_dir = game.center_of(game.next_toward(my_cell, game.field_player)) - global_position
	else:
		spd = speed * 0.45
		target_dir = _wander(delta)

	target_dir.y = 0.0
	if target_dir.length() > 0.05:
		var d := target_dir.normalized()
		velocity = Vector3(d.x * spd, 0, d.z * spd)
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 8.0 * delta)
	else:
		velocity = Vector3.ZERO
	move_and_slide()

	if dist < 1.5 and atk_cd <= 0.0 and not player.dead:
		atk_cd = atk_rate
		player.take_damage(dmg)

	var sway := sin(t * (6.0 if kind == "runner" else 3.0)) * 0.12
	arm_l.rotation.x = 1.4 + sway
	arm_r.rotation.x = 1.4 - sway
	model.rotation.z = sway * 0.4

	groan_t -= delta
	if groan_t <= 0.0:
		groan_t = randf_range(4.0, 9.0)
		groan.play()

func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	alert_t = 10.0
	body_mat.albedo_color = Color(1.0, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(body_mat, "albedo_color", base_color, 0.25)
	if hp <= 0.0:
		_die()

func _die() -> void:
	dead = true
	collision_layer = 0
	game.on_zombie_killed(kind)
	var tw := model.create_tween()
	tw.tween_property(model, "rotation:x", -1.5, 0.5)
	tw.parallel().tween_property(model, "position:y", -0.6, 2.0)
	get_tree().create_timer(3.0).timeout.connect(queue_free)
