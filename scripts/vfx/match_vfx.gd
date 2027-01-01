class_name MatchVFX
extends RefCounted

## Juicy AAA Imperial Jade & Gold Match, Combo & Victory VFX Spawner.
## Renders twin expanding shockwave rings, a curved luminous gold-emerald energy bridge
## between matched tiles, sparkling diamond bursts (CPUParticles2D), and embossed Cinzel
## combo callouts — 100% GL Compatibility safe & leak-free.

const ImperialAmbientVFX = preload("res://scripts/vfx/imperial_ambient_vfx.gd")
const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

class ShockwaveRing extends Control:
	var progress: float = 0.0
	var max_radius: float = 54.0
	var primary_col: Color = Color(1.0, 0.86, 0.38, 0.95)
	var secondary_col: Color = Color(0.28, 0.92, 0.62, 0.85)

	func _draw() -> void:
		var center := size * 0.5
		var r1 := lerpf(10.0, max_radius, progress)
		var r2 := lerpf(6.0, max_radius * 0.72, progress)
		var alpha := (1.0 - progress) * (1.0 - progress)
		var w1 := lerpf(4.5, 1.2, progress)
		var w2 := lerpf(3.0, 0.8, progress)
		if alpha > 0.01:
			draw_arc(center, r1, 0.0, TAU, 18, Color(primary_col.r, primary_col.g, primary_col.b, alpha * primary_col.a), w1, false)
			draw_arc(center, r2, 0.0, TAU, 16, Color(secondary_col.r, secondary_col.g, secondary_col.b, alpha * secondary_col.a), w2, false)
			# Soft inner radial flash on initial impact
			if progress < 0.35:
				var flash_a := (1.0 - progress / 0.35) * 0.35
				draw_circle(center, r2 * 0.65, Color(1.0, 0.95, 0.72, flash_a))

class EnergyBridge extends Control:
	var p_start: Vector2 = Vector2.ZERO
	var p_ctrl: Vector2 = Vector2.ZERO
	var p_end: Vector2 = Vector2.ZERO
	var progress: float = 0.0
	var arc_col: Color = Color(1.0, 0.88, 0.42, 1.0)
	var glow_col: Color = Color(0.25, 0.92, 0.60, 0.65)

	func _draw() -> void:
		var steps := 10
		var pts := PackedVector2Array()
		var t_head := clampf(progress * 1.45, 0.0, 1.0)
		var t_tail := clampf((progress - 0.32) * 1.55, 0.0, 1.0)
		if t_head <= t_tail + 0.01:
			return
		for i in range(steps + 1):
			var t := lerpf(t_tail, t_head, float(i) / float(steps))
			var omt := 1.0 - t
			var pt := omt * omt * p_start + 2.0 * omt * t * p_ctrl + t * t * p_end
			pts.append(pt)
		var fade := 1.0 - pow(progress, 1.8)
		if pts.size() >= 2 and fade > 0.01:
			draw_polyline(pts, Color(glow_col.r, glow_col.g, glow_col.b, fade * 0.50), 7.0 * fade + 1.5, false)
			draw_polyline(pts, Color(arc_col.r, arc_col.g, arc_col.b, fade * 0.95), 3.4 * fade + 1.0, false)
			var head_pt := pts[pts.size() - 1]
			draw_circle(head_pt, 5.0 * fade + 1.5, Color(1.0, 0.96, 0.80, fade))

static func spawn_match_fx(parent: Node, pos1: Vector2, pos2: Vector2, combo_count: int, track_list: Array) -> void:
	if not parent or not parent.is_inside_tree():
		return
	var mid := (pos1 + pos2) * 0.5
	var high_combo := combo_count >= 3

	# 1. Twin expanding golden-emerald shockwave rings at both tile centers
	for pt in [pos1, pos2]:
		var ring := ShockwaveRing.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.z_index = 92
		var r_max := 68.0 if high_combo else 52.0
		ring.max_radius = r_max
		ring.size = Vector2(r_max * 2.4, r_max * 2.4)
		ring.position = pt - ring.size * 0.5
		if high_combo:
			ring.primary_col = Color(1.0, 0.90, 0.36, 1.0)
			ring.secondary_col = Color(0.32, 0.98, 0.68, 0.95)
		parent.add_child(ring)
		track_list.append(ring)

		var ring_id := ring.get_instance_id()
		var tw := ring.create_tween()
		tw.tween_method(func(v: float):
			var r := instance_from_id(ring_id) as ShockwaveRing
			if r != null:
				r.progress = v
				r.queue_redraw()
		, 0.0, 1.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			var r := instance_from_id(ring_id)
			if r != null:
				track_list.erase(r)
				r.queue_free()
		)

	# 2. Luminous curved golden-jade energy bridge (tightly bounded to pair rect, not full screen!)
	if pos1.distance_to(pos2) > 20.0:
		var perp := (pos2 - pos1).orthogonal().normalized()
		var lift := clampf(pos1.distance_to(pos2) * 0.22, 24.0, 88.0)
		var ctrl_world := mid + (perp if perp.y < 0.0 else -perp) * lift
		var b_min := Vector2(minf(minf(pos1.x, pos2.x), ctrl_world.x) - 16.0, minf(minf(pos1.y, pos2.y), ctrl_world.y) - 16.0)
		var b_max := Vector2(maxf(maxf(pos1.x, pos2.x), ctrl_world.x) + 16.0, maxf(maxf(pos1.y, pos2.y), ctrl_world.y) + 16.0)
		var bridge := EnergyBridge.new()
		bridge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bridge.z_index = 93
		bridge.position = b_min
		bridge.size = b_max - b_min
		bridge.p_start = pos1 - b_min
		bridge.p_end = pos2 - b_min
		bridge.p_ctrl = ctrl_world - b_min
		parent.add_child(bridge)
		track_list.append(bridge)

		var bridge_id := bridge.get_instance_id()
		var btw := bridge.create_tween()
		btw.tween_method(func(v: float):
			var b := instance_from_id(bridge_id) as EnergyBridge
			if b != null:
				b.progress = v
				b.queue_redraw()
		, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		btw.tween_callback(func():
			var b := instance_from_id(bridge_id)
			if b != null:
				track_list.erase(b)
				b.queue_free()
		)

	# 3. Crisp radiant gold & emerald diamond particle bursts
	for burst_pt in [pos1, pos2]:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.z_index = 94
		holder.position = burst_pt
		parent.add_child(holder)
		track_list.append(holder)

		var p := CPUParticles2D.new()
		p.texture = ImperialAmbientVFX.get_star_texture()
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = 9 if high_combo else 6
		p.lifetime = 0.45 if high_combo else 0.36
		p.direction = Vector2(0.0, -1.0)
		p.spread = 180.0
		p.gravity = Vector2(0.0, 65.0)
		p.initial_velocity_min = 42.0
		p.initial_velocity_max = 128.0 if high_combo else 96.0
		p.damping_min = 45.0
		p.damping_max = 80.0
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.85 if high_combo else 0.65
		p.angular_velocity_min = -180.0
		p.angular_velocity_max = 180.0
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
		grad.colors = PackedColorArray([
			Color(1.0, 0.98, 0.86, 1.0),
			Color(1.0, 0.84, 0.32, 0.95),
			Color(0.30, 0.95, 0.64, 0.72),
			Color(1.0, 0.88, 0.40, 0.0)
		])
		p.color_ramp = grad
		p.emitting = true
		holder.add_child(p)

		var holder_id := holder.get_instance_id()
		var ptw := holder.create_tween()
		ptw.tween_interval(0.62)
		ptw.tween_callback(func():
			var h := instance_from_id(holder_id)
			if h != null:
				track_list.erase(h)
				h.queue_free()
		)

	# 4. Regal Embossed Cinzel Floating Combo Callout (x2+)
	if combo_count >= 2:
		var callout := Label.new()
		callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		callout.z_index = 96
		var phrase := "FLOW ×%d" % combo_count
		if combo_count >= 5:
			phrase = "DRAGON FLOW ×%d!" % combo_count
		elif combo_count >= 3:
			phrase = "IMPERIAL ×%d!" % combo_count
		callout.text = phrase
		ImperialUITheme.apply_display_font(callout, 22 if high_combo else 18, true)
		callout.add_theme_color_override("font_color", Color(1.0, 0.91, 0.48, 1.0) if high_combo else Color(0.98, 0.93, 0.72, 1.0))
		callout.add_theme_color_override("font_outline_color", Color(0.04, 0.14, 0.09, 0.96))
		callout.add_theme_constant_override("outline_size", 5)
		callout.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
		callout.add_theme_constant_override("shadow_offset_y", 3)
		callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		callout.size = Vector2(240, 36)
		callout.pivot_offset = Vector2(120, 18)
		callout.position = mid - Vector2(120, 28)
		callout.scale = Vector2(0.5, 0.5)
		parent.add_child(callout)
		track_list.append(callout)

		var callout_id := callout.get_instance_id()
		var ctw := callout.create_tween().set_parallel(true)
		ctw.tween_property(callout, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ctw.tween_property(callout, "position:y", callout.position.y - 46.0, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ctw.tween_property(callout, "modulate:a", 0.0, 0.34).set_delay(0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ctw.chain().tween_callback(func():
			var c := instance_from_id(callout_id)
			if c != null:
				track_list.erase(c)
				c.queue_free()
		)

static func spawn_victory_celebration(parent: Control) -> void:
	if not parent or not parent.is_inside_tree():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveManager"):
		if bool(tree.root.get_node("SaveManager").get_setting("reduced_motion", false)):
			return

	var holder := Control.new()
	holder.name = "VictoryCelebrationFX"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 98
	var sz := parent.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(1280, 720)
	holder.position = Vector2(sz.x * 0.5, sz.y * 0.45)
	parent.add_child(holder)

	var burst := CPUParticles2D.new()
	burst.texture = ImperialAmbientVFX.get_star_texture()
	burst.one_shot = true
	burst.explosiveness = 0.82
	burst.amount = 42
	burst.lifetime = 1.65
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 165.0
	burst.gravity = Vector2(0.0, 120.0)
	burst.initial_velocity_min = 120.0
	burst.initial_velocity_max = 310.0
	burst.scale_amount_min = 0.45
	burst.scale_amount_max = 1.15
	burst.angular_velocity_min = -160.0
	burst.angular_velocity_max = 160.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.85, 1.0),
		Color(1.0, 0.84, 0.32, 0.96),
		Color(0.32, 0.96, 0.65, 0.80),
		Color(1.0, 0.88, 0.40, 0.0)
	])
	burst.color_ramp = grad
	burst.emitting = true
	holder.add_child(burst)

	var v_holder_id := holder.get_instance_id()
	var tw := holder.create_tween()
	tw.tween_interval(1.9)
	tw.tween_callback(func():
		var h := instance_from_id(v_holder_id)
		if h != null:
			h.queue_free()
	)
