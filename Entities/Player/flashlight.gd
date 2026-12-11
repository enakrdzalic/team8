extends PointLight2D

# Beam points along +X, then rotates to the player's last facing.
const BEAM_HALF_ANGLE := 0.52
const BEAM_REACH := 120.0
const GLOW_RADIUS := 36.0

@export_range(1.0, 30.0, 0.5) var turn_speed: float = 20.0
@export_range(0.0, 1.0, 0.05) var texture_detail_strength: float = 0.35
# Base lamp brightness. Flicker multiplies this, like a real oil flame.
const BASE_ENERGY := 1.55

var glow_enabled := false
var was_enabled := false
# Lantern cone along +X. Distances are in character-heights (the sprite is 1 tall).
# The body sits inside the back of the beam, the same way the reference lantern
# wraps the character, and the bright pool is the stretch of ground in front.
const CH := 36.0
const BACK := -0.6
const FRONT := 2.8

# Oil-lamp flicker: mostly steady, then short flutter bursts that deepen
# as the last of the fluid burns off.
var _flicker_strength := 0.0
var _next_event_in := 0.0
var _event_time_left := 0.0
var _event_intensity := 0.0
var _dip_phase := 0.0
var _idle_phase := 0.0
var _energy_mul := 1.0
var _base_color: Color


func _ready() -> void:
	# Cancels the player's scale of 2 so texture pixels map 1:1 with world pixels.
	scale = Vector2.ONE * 0.5
	texture = _make_beam_texture(texture)
	texture_scale = 64.0 / CH
	energy = BASE_ENERGY
	_base_color = color
	blend_mode = Light2D.BLEND_MODE_ADD
	enabled = false
	_schedule_next_event(true)
	# Snap to the player's starting facing so the beam doesn't swing from +X.
	var body := get_parent() as CharacterBody2D
	if body != null:
		var aim := _aim_from_body(body)
		if aim.length_squared() >= 0.001:
			rotation = aim.angle()


func _aim_from_body(body: CharacterBody2D) -> Vector2:
	# Prefer look direction so dragging-backwards still aims the lamp where the
	# character faces (toward the hauled body), not the move vector.
	if body.has_method("get_look_direction"):
		var look: Variant = body.call("get_look_direction")
		if look is Vector2 and look.length_squared() >= 0.001:
			return look
	var facing: Variant = body.get("last_direction")
	if facing is Vector2 and facing.length_squared() >= 0.001:
		return facing
	return Vector2.RIGHT


func _process(delta: float) -> void:
	if enabled and not was_enabled:
		print("TORCH ON")
	was_enabled = enabled

	var body := get_parent() as CharacterBody2D
	if body != null:
		var aim := _aim_from_body(body)
		var blend := 1.0 - exp(-turn_speed * delta)
		rotation = lerp_angle(rotation, aim.angle(), blend)

	# if not enabled:
	# 	_energy_mul = 1.0
	# 	energy = BASE_ENERGY
	# 	color = _base_color
	# 	return
	# var facing: Variant = body.get("last_direction")
	# var aim := Vector2.RIGHT
	# if facing is Vector2 and facing.length_squared() >= 0.001:
	# 	aim = facing
	# var blend := 1.0 - exp(-turn_speed * delta)
	# rotation = lerp_angle(rotation, aim.angle(), blend)

	_update_flicker(delta)
	energy = BASE_ENERGY * _energy_mul
	color = _base_color


func set_flicker_strength(strength: float) -> void:
	_flicker_strength = clampf(strength, 0.0, 1.0)


# True when this world point sits inside the lit cone (not just near the player).
func point_in_beam(world_pos: Vector2) -> bool:
	if not enabled:
		return false
	# Texture pixels map through texture_scale; shade space divides by CH.
	# shade = local / (texture_scale * CH) = local / 64.
	var local := to_local(world_pos)
	var shade := local / 64.0
	return _shade(shade.x, shade.y) > 0.04


# Fraction of a body's footprint lit by the beam (0..1). Uses a 3x3 sample grid.
func beam_coverage(world_center: Vector2, half_extents: Vector2) -> float:
	if not enabled:
		return 0.0
	var hits := 0
	var total := 0
	for yi in 3:
		for xi in 3:
			var u := float(xi) / 2.0
			var v := float(yi) / 2.0
			var sample := world_center + Vector2(
				lerpf(-half_extents.x, half_extents.x, u),
				lerpf(-half_extents.y, half_extents.y, v),
			)
			total += 1
			if point_in_beam(sample):
				hits += 1
	return float(hits) / float(total)


func _update_flicker(delta: float) -> void:
	_idle_phase += delta * (1.6 + _flicker_strength * 2.4)

	# Tiny living-flame sway even when oil is full.
	var idle := 1.0 - 0.035 * (0.5 + 0.5 * sin(_idle_phase)) - 0.02 * _flicker_strength * sin(_idle_phase * 2.7)
	var mul := idle

	if _flicker_strength <= 0.001:
		_energy_mul = lerpf(_energy_mul, mul, 1.0 - exp(-delta * 10.0))
		return

	if _event_time_left > 0.0:
		_event_time_left -= delta
		_dip_phase += delta * (14.0 + _event_intensity * 10.0)
		# Uneven flame: irregular dips, not a smooth sine.
		var flutter := absf(sin(_dip_phase)) * absf(sin(_dip_phase * 0.37 + 1.7))
		var deep := 1.0 - _event_intensity * (0.35 + 0.55 * flutter)
		# Occasional near-extinguish pops near empty.
		if _flicker_strength > 0.7 and sin(_dip_phase * 0.19) > 0.92:
			deep *= 0.25 + 0.2 * randf()
		mul = minf(mul, deep)
		if _event_time_left <= 0.0:
			_schedule_next_event(false)
	else:
		_next_event_in -= delta
		if _next_event_in <= 0.0:
			_start_flicker_event()

	# Ease toward the target so it feels like air feeding a flame, not TV static.
	var follow := 8.0 + _flicker_strength * 10.0
	_energy_mul = lerpf(_energy_mul, mul, 1.0 - exp(-delta * follow))
	_energy_mul = clampf(_energy_mul, 0.08, 1.05)


func _start_flicker_event() -> void:
	_event_intensity = lerpf(0.35, 1.0, _flicker_strength) * randf_range(0.7, 1.0)
	_event_time_left = randf_range(0.12, 0.28) + _flicker_strength * randf_range(0.15, 0.55)
	_dip_phase = randf() * TAU


func _schedule_next_event(initial: bool) -> void:
	# Fuller oil: rare gentle flutters. Last seconds: frequent coughing fits.
	var min_gap := lerpf(2.8, 0.18, _flicker_strength)
	var max_gap := lerpf(6.5, 0.55, _flicker_strength)
	_next_event_in = 0.05 if initial else randf_range(min_gap, max_gap)


func _make_beam_texture(detail_texture: Texture2D) -> Texture2D:
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var detail: Image
	if detail_texture != null and texture_detail_strength > 0.0:
		detail = detail_texture.get_image()
		if detail != null and (detail.is_empty() or (detail.is_compressed() and detail.decompress() != OK)):
			detail = null
		if detail != null:
			detail.resize(size, size, Image.INTERPOLATE_BILINEAR)

	var origin := Vector2(size * 0.5, size * 0.5)
	for y in size:
		for x in size:
			var p := (Vector2(x + 0.5, y + 0.5) - origin) / CH
			var light := _shade(p.x, p.y)
			var pixel := Color(light, light, light, light)
			if detail != null:
				var textured_pixel := pixel * detail.get_pixel(x, y)
				pixel = pixel.lerp(textured_pixel, texture_detail_strength)
			image.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(image)


func _shade(x: float, y: float) -> float:
	var half := _half_width(x)
	if half <= 0.001:
		return 0.0
	var side := absf(y) / half
	if side >= 1.0:
		return 0.0
	var across := 1.0 - smoothstep(0.55, 1.0, side)
	return clampf(across * 0.85, 0.0, 1.0)


# Rounded cone: narrow just behind the sprite, widest ahead of it, round at the far end.
func _half_width(x: float) -> float:
	if x <= BACK or x >= FRONT:
		return 0.0
	var u := (x - BACK) / (FRONT - BACK)
	var body := pow(sin(u * PI), 0.36)
	var bias := 0.9 + 0.38 * pow(u, 0.75)
	return 1.58 * body * bias
