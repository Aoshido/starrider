extends Control

# Pick your main scene here in the Inspector if it lives somewhere else
@export_file("*.tscn") var game_scene := "res://Assets/main.tscn"


var background: Node2D
var starting := false


func _ready() -> void:
	var view := get_viewport_rect().size
	add_image("res://Assets/StarRiderBG.png", Vector2.ZERO)
	add_image("res://Assets/StarRiderBGStars.png", Vector2.ZERO)

	# Added before the title and button, so it stays behind them
	background = Node2D.new()
	add_child(background)
	draw_constellation()

	# Optional art: Title.png and StartButton.png
	if ResourceLoader.exists("res://Assets/Title.png"):
		var title := add_image("res://Assets/Title.png", Vector2.ZERO)
		title.position = Vector2((view.x - title.texture.get_width()) / 2, 0).round()

	var button: BaseButton
	var size_of_button := Vector2(80, 24)
	if ResourceLoader.exists("res://Assets/StartButton.png"):
		var picture := TextureButton.new()
		picture.texture_normal = load("res://Assets/StartButton.png")
		size_of_button = picture.texture_normal.get_size()
		button = picture
	else:
		var plain := Button.new()
		plain.text = "Start game"
		plain.add_theme_font_size_override("font_size", 10)
		plain.custom_minimum_size = size_of_button
		button = plain

	button.position = Vector2((view.x - size_of_button.x) / 2, view.y * 0.65).round()
	button.pressed.connect(start_game)
	add_child(button)
	button.grab_focus()   # Space or Enter also starts

	# The Title node you add in the editor is drawn on top of everything
	if has_node("Title"):
		move_child($Title, -1)
		add_glow($Title)


func add_image(file: String, pos: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(file)
	sprite.centered = false
	sprite.position = pos
	add_child(sprite)
	return sprite


# Slowly draws up to 8 stars, fades them out, then starts a new one
func draw_constellation() -> void:
	var view := get_viewport_rect().size
	var group := Node2D.new()
	group.modulate.a = 0.6
	background.add_child(group)
	var lines := Node2D.new()
	var dots := Node2D.new()
	group.add_child(lines)
	group.add_child(dots)

	var count := randi_range(5, 8)
	var previous := Vector2.ZERO
	var reveal := group.create_tween()
	for i in count:
		var pos := Vector2(lerpf(25, view.x - 25, i / (count - 1.0)), randf_range(25, view.y - 25))
		if i > 0:
			reveal.tween_callback(add_line.bind(lines, previous, pos))
			reveal.tween_interval(0.9)
		reveal.tween_callback(add_star.bind(dots, pos))
		previous = pos

	reveal.tween_interval(3.0)
	reveal.tween_property(group, "modulate:a", 0.0, 1.5)
	reveal.tween_callback(func():
		group.queue_free()
		draw_constellation())


func add_line(parent: Node, from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = Color("ffe17d")
	line.add_point(from)
	line.add_point(from)
	parent.add_child(line)
	line.create_tween().tween_method(func(p: Vector2): line.set_point_position(1, p), from, to, 0.9)


func add_star(parent: Node, pos: Vector2) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://Assets/StarRiderAssets.png")
	atlas.region = Rect2(16 * 3, 0, 16, 16)
	var star := Sprite2D.new()
	star.texture = atlas
	star.position = pos
	star.modulate.a = 0.0
	parent.add_child(star)
	star.create_tween().tween_property(star, "modulate:a", 1.0, 0.6)


# Faint copies of the title, nudged outwards behind it, make a soft halo
func add_glow(title: Sprite2D) -> void:
	var glow := Node2D.new()
	glow.show_behind_parent = true
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for distance in [1.0, 2.0, 3.0]:
		for i in 8:
			var copy := title.duplicate() as Sprite2D
			copy.position = Vector2.from_angle(TAU * i / 8.0) * distance
			copy.rotation = 0.0
			copy.scale = Vector2.ONE
			copy.material = additive
			copy.modulate = Color(1.0, 0.75, 0.35, 0.025)   # last number = strength
			glow.add_child(copy)
	title.add_child(glow)

	# Slow breathing
	var pulse := glow.create_tween().set_loops()
	pulse.tween_property(glow, "modulate:a", 0.5, 1.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(glow, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_SINE)


# Space or Enter starts, even if the button has lost focus
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		start_game()


func start_game() -> void:
	if starting:
		return
	starting = true
	get_tree().change_scene_to_file.call_deferred(game_scene)
