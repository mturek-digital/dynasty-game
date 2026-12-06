extends Node3D
## Kamera izometryczna: jedzie za władcą (follow). Dwa palce na gładziku / środkowy przycisk = rozejrzenie się
## (kamera wraca do władcy, gdy ten ruszy albo po C). Bez władcy WASD przesuwa mapę.
## Kółko myszy lub szczypanie = zoom, Q/E = obrót o 90°.

var cam: Camera3D
var yaw_target := deg_to_rad(-45.0)
var zoom := 14.0
var bounds := Rect2(0, 0, 30, 30)
var follow: Node3D = null       # władca
var free_look := false          # gracz rozgląda się po mapie


func _ready() -> void:
	rotation.y = yaw_target
	var pitch := Node3D.new()
	pitch.rotation.x = deg_to_rad(-35.264)
	add_child(pitch)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.position = Vector3(0, 0, 40)
	cam.near = 0.5
	cam.far = 150.0
	# efekt makiety (tilt-shift): rozmycie bliskiego i dalekiego planu
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 52.0
	attrs.dof_blur_far_transition = 14.0
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = 28.0
	attrs.dof_blur_near_transition = 8.0
	attrs.dof_blur_amount = 0.06
	cam.attributes = attrs
	pitch.add_child(cam)
	cam.current = true


func _process(delta: float) -> void:
	if follow != null and is_instance_valid(follow):
		if follow.get("moving"):
			free_look = false
		if not free_look:
			var tgt := Vector3(follow.position.x, follow.position.y, follow.position.z)
			position = position.lerp(tgt, minf(1.0, delta * 5.0))
		rotation.y = lerp_angle(rotation.y, yaw_target, minf(1.0, delta * 8.0))
		cam.size = lerpf(cam.size, zoom, minf(1.0, delta * 10.0))
		return
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.z += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1
	if move != Vector3.ZERO:
		var yaw_basis := Basis(Vector3.UP, rotation.y)
		position += (yaw_basis * move.normalized()) * delta * zoom * 0.8
		position.x = clampf(position.x, bounds.position.x, bounds.end.x)
		position.z = clampf(position.z, bounds.position.y, bounds.end.y)
	rotation.y = lerp_angle(rotation.y, yaw_target, minf(1.0, delta * 8.0))
	cam.size = lerpf(cam.size, zoom, minf(1.0, delta * 10.0))


func _pan(local_move: Vector3) -> void:
	free_look = true
	var yaw_basis := Basis(Vector3.UP, rotation.y)
	position += yaw_basis * local_move
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(4.0, zoom * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(40.0, zoom * 1.1)
	elif event is InputEventPanGesture:
		# gładzik MacBooka: przesuwanie dwoma palcami = przesuwanie mapy
		_pan(Vector3(event.delta.x, 0, event.delta.y) * zoom * 0.012)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
		# przeciąganie środkowym przyciskiem myszy
		var vp := get_viewport().get_visible_rect().size.y
		_pan(Vector3(-event.relative.x, 0, -event.relative.y) * zoom / maxf(vp, 1.0) * 1.4)
	elif event is InputEventMagnifyGesture:
		zoom = clampf(zoom / event.factor, 4.0, 40.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			yaw_target += PI * 0.5
		elif event.keycode == KEY_E:
			yaw_target -= PI * 0.5
		elif event.keycode == KEY_C:
			free_look = false   # kamera wraca do władcy
