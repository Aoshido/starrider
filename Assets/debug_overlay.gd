extends CanvasLayer

# Debug values on screen. F1 hides/shows. Never appears in release exports.

static var shown := false   # remembered between retries

var label := Label.new()

@onready var main := get_parent()


func _ready() -> void:
	layer = 10
	visible = shown
	label.position = Vector2(4, 24)
	label.add_theme_font_size_override("font_size", 8)
	add_child(label)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_F1:
		shown = not shown
		visible = shown


func _process(_delta: float) -> void:
	label.text = "step %d  %s\nspeed %.0f\nstars %d" % [
		main.speed_level,
		"SPEEDING UP" if main.speeding_up else "steady",
		main.scroll_speed,
		main.path.size(),
	]
