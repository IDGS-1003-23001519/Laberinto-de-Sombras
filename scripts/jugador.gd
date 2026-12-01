extends CharacterBody3D

signal died
signal damaged

const MAG := 12
const MAX_RESERVE := 36
const SPEED := 3.0   
const RUN := 5.5

var game
var flicker_enabled := false

var health := 100.0
var stamina := 100.0
var battery := 100.0
var ammo_mag := 12
var ammo_reserve := 24
var flashlight_on := true
var reloading := false
var reload_t := 0.0
var shoot_cd := 0.0
var invuln := 0.0
var dead := false
var running := false
var moving := false
var stamina_locked := false

var pivot: Node3D
var spring: SpringArm3D
var cam: Camera3D
var light: SpotLight3D
var model: Node3D
var leg_l: Node3D
var leg_r: Node3D
var flash: MeshInstance3D
var flash_light: OmniLight3D
var flash_t := 0.0
var pitch := 0.0
var step_t := 0.0
var bob := 0.0
var flicker_t := 0.0

func _ready() -> void:
	collision_layer = 2   # jugadora
	collision_mask = 1    # paredes
	model = $Modelo
	pivot = $PivoteCamara
	spring = $PivoteCamara/BrazoCamara
	cam = $PivoteCamara/BrazoCamara/Camara
	light = $PivoteCamara/Linterna
	leg_l = $Modelo/PivotePiernaIzquierda
	leg_r = $Modelo/PivotePiernaDerecha
	flash = $Modelo/DestelloBoca
	flash_light = $Modelo/LuzDisparo
	cam.make_current()

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0025)
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.0, 0.8)
		pivot.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if dead:
		return
	shoot_cd = maxf(shoot_cd - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)

	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash.visible = false
			flash_light.visible = false

	if reloading:
		reload_t -= delta
		if reload_t <= 0.0:
			var take := mini(MAG - ammo_mag, ammo_reserve)
			ammo_mag += take
			ammo_reserve -= take
			reloading = false

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_action_just_pressed("fire"):
			shoot()
	if Input.is_action_just_pressed("reload"):
		start_reload()
	if Input.is_action_just_pressed("flashlight") and battery > 0.0:
		flashlight_on = not flashlight_on
		EfectosSonido.play("click")

	var iv := Input.get_vector("left", "right", "forward", "back")
	moving = iv.length() > 0.1
	var wants_run := Input.is_action_pressed("sprint") and moving
	if stamina_locked and stamina > 25.0:
		stamina_locked = false
	running = wants_run and stamina > 0.0 and not stamina_locked
	if running:
		stamina -= 22.0 * delta
		if stamina <= 0.0:
			stamina = 0.0
			stamina_locked = true
	else:
		stamina = minf(100.0, stamina + 14.0 * delta)
	var spd := RUN if running else SPEED
	var dir := (global_transform.basis * Vector3(iv.x, 0, iv.y)).normalized()
	velocity = Vector3(dir.x * spd, 0, dir.z * spd)
	move_and_slide()

	# animacion y pasos
	if moving:
		bob += delta * (11.0 if running else 7.0)
		leg_l.rotation.x = sin(bob) * 0.7
		leg_r.rotation.x = -sin(bob) * 0.7
		step_t -= delta
		if step_t <= 0.0:
			EfectosSonido.play("step", -9.0, randf_range(0.9, 1.1))
			step_t = 0.28 if running else 0.5
	else:
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, 10.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, 10.0 * delta)

	# linterna
	if flashlight_on:
		battery -= 0.45 * delta
		if battery <= 0.0:
			battery = 0.0
			flashlight_on = false
	var e := 7.0
	if battery < 20.0:
		e = 7.0 * clampf(battery / 20.0, 0.12, 1.0)
	if flicker_enabled:
		flicker_t -= delta
		if flicker_t <= 0.0 and randf() < 0.008:
			flicker_t = randf_range(0.12, 0.4)
		if flicker_t > 0.0 and fmod(flicker_t, 0.08) < 0.04:
			e *= 0.08
	light.visible = flashlight_on
	light.light_energy = e

func shoot() -> void:
	if dead or reloading or shoot_cd > 0.0:
		return
	if ammo_mag <= 0:
		EfectosSonido.play("click")
		if ammo_reserve > 0:
			start_reload()
		return
	ammo_mag -= 1
	shoot_cd = 0.4
	EfectosSonido.play("shot", -2.0)
	flash.visible = true
	flash_light.visible = true
	flash_t = 0.06
	game.alert_noise(global_position, 22.0, 6.0)   # el disparo atrae zombis
	var from := cam.global_position
	var to := from + (-cam.global_transform.basis.z) * 60.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)   # paredes + zombis
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty() and r["collider"].has_method("take_damage"):
		r["collider"].take_damage(35.0)

func start_reload() -> void:
	if reloading or ammo_mag >= MAG or ammo_reserve <= 0 or dead:
		return
	reloading = true
	reload_t = 1.4
	EfectosSonido.play("reload")

func take_damage(amount: float) -> void:
	if dead or invuln > 0.0:
		return
	health -= amount
	invuln = 0.5
	EfectosSonido.play("hurt")
	damaged.emit()
	if health <= 0.0:
		health = 0.0
		dead = true
		velocity = Vector3.ZERO
		var tw := model.create_tween()
		tw.tween_property(model, "rotation:x", -1.5, 0.6)
		died.emit()
