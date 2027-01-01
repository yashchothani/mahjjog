extends Control

## Imperial Jade splash screen with sculpted phoenix crest bloom & smooth fade into Main Menu.

const ImperialUITheme = preload("res://scripts/ui/imperial_ui_theme.gd")

@onready var content_box: VBoxContainer = $CenterContainer/VBox
@onready var crest_tex: TextureRect = $CenterContainer/VBox/CrestTexture
@onready var subtitle_lbl: Label = $CenterContainer/VBox/Subtitle
@onready var studio_lbl: Label = get_node_or_null("CenterContainer/VBox/StudioLabel") as Label

var _has_transitioned: bool = false

func _ready() -> void:
	ImperialUITheme.apply_imperial_theme(self)
	if subtitle_lbl:
		ImperialUITheme.apply_display_font(subtitle_lbl, 16, true)
	if studio_lbl:
		ImperialUITheme.apply_ui_font(studio_lbl, 12, "semibold")

	var vp_size := get_viewport_rect().size
	if crest_tex and vp_size.x > 0.0 and vp_size.y > 0.0:
		var max_w := clampf(vp_size.x - 56.0, 220.0, 440.0)
		var max_h := clampf(vp_size.y * 0.52, 130.0, 260.0)
		var ratio := 440.0 / 260.0
		var w := minf(max_w, max_h * ratio)
		var h := w / ratio
		crest_tex.custom_minimum_size = Vector2(w, h)

	content_box.modulate.a = 0.0
	content_box.scale = Vector2(0.92, 0.92)
	content_box.pivot_offset = Vector2(crest_tex.custom_minimum_size.x * 0.5, (crest_tex.custom_minimum_size.y + 60.0) * 0.5) if crest_tex else Vector2(220, 155)

	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(content_box, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(content_box, "scale", Vector2.ONE, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(0.65)
	tween.tween_property(content_box, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_go_to_menu)

func _go_to_menu() -> void:
	if _has_transitioned:
		return
	_has_transitioned = true
	get_tree().change_scene_to_file("res://scenes/menus/main_menu.tscn")

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_go_to_menu()
