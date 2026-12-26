extends Node2D

const STAR := preload("res://Assets/star.tscn")

const BG := preload("res://Assets/StarRiderBG.png")
const BG_STARS := preload("res://Assets/StarRiderBGStars.png")

@export var start_speed := 25.0
@export var speed_gain := 10.0   # added every second
@export var max_speed := 180.0
@export var gap_growth := 0.5   # 0 = gaps never widen, 1 = widen fully with speed

var scroll_speed := 0.0
var last_star := Vector2(60, 90)
var camera: Camera2D
var path: Line2D
var game_over := false
var restart_delay := 0.5

@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	# Smoother motion at high speed
	Engine.physics_ticks_per_second = 120
	get_tree().physics_interpolation = true
	last_star.y = get_viewport_rect().size.y * 0.5
	scroll_speed = start_speed
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)
	add_background(BG, 0.05, -20)
	add_background(BG_STARS, 0.2, -10)
	path = Line2D.new()
	path.width = 1.0
	path.default_color = Color("ffe17d")
	add_child(path)
	add_star(last_star)
	player.position = last_star + Vector2(0, -10)
	player.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if game_over:
		restart_delay -= delta
		if restart_delay <= 0 and Input.is_action_just_pressed("jump"):
			get_tree().reload_current_scene()
		return

	var view := get_viewport_rect().size
	scroll_speed = min(scroll_speed + speed_gain * delta, max_speed)
	camera.position.x += scroll_speed * delta

	# The player speeds up with the game, always faster than the scroll
	player.pace = max(1.0, scroll_speed * 1.4 / player.speed)

	# The left edge pushes the player, it never kills
	player.position.x = max(player.position.x, camera.position.x + 4)
	# Camera catches up if the player runs ahead
	camera.position.x = max(camera.position.x, player.position.x - view.x * 0.6)

	trace_path()

	# Spawn stars ahead. Gaps widen with speed because jumps travel farther
	while last_star.x < camera.position.x + view.x + 100 * player.pace:
		spawn_column(view)

	# Remove stars that scrolled away
	for star in get_tree().get_nodes_in_group("stars"):
		if star.position.x < camera.position.x - 40:
			star.queue_free()

	# Death: only by falling
	if player.position.y > view.y + 20:
		show_constellation(view)


# Redraw the path squeezed to fit on one screen
func show_constellation(view: Vector2) -> void:
	game_over = true
	player.set_physics_process(false)

	var layer := CanvasLayer.new()
	add_child(layer)

	for texture in [BG, BG_STARS]:
		var background := Sprite2D.new()
		background.texture = texture
		background.centered = false
		layer.add_child(background)

	var points := path.points
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = Color("ffe17d")
	layer.add_child(line)

	if points.size() > 0:
		var low := points[0]
		var high := points[0]
		for p in points:
			low = low.min(p)
			high = high.max(p)
		var area := (high - low).max(Vector2.ONE)

		for p in points:
			var pos := Vector2(40, 50) + (p - low) / area * (view - Vector2(80, 100))
			line.add_point(pos)

			var dot := Sprite2D.new()
			var DOT := AtlasTexture.new()
			
			DOT.atlas = preload("res://Assets/StarRiderAssets.png")
			DOT.region = Rect2(16*3, 0, 16, 16)
			dot.texture = DOT
			dot.position = pos
			layer.add_child(dot)

	var label := Label.new()
	label.text = "%d stars  -  press jump to retry" % points.size()
	label.position = Vector2(10, 8)
	layer.add_child(label)


# One "safe" star that's always reachable, plus optional ones above and below
func spawn_column(view: Vector2) -> void:
	last_star.x += randf_range(55, 75) * (1.0 + (player.pace - 1.0) * gap_growth)
	last_star.y = clamp(last_star.y + randf_range(-30, 30), 70, view.y - 40)
	add_star(last_star)

	for side in [-1, 1]:
		if randf() < 0.6:
			var extra := last_star
			extra.x += randf_range(-12, 12)
			extra.y = clamp(extra.y + side * randf_range(38, 55), 30, view.y - 20)
			if abs(extra.y - last_star.y) > 30:
				add_star(extra)


# A looping layer. Smaller scroll = looks farther away
func add_background(texture: Texture2D, scroll: float, depth: int) -> void:
	var layer := Parallax2D.new()
	layer.scroll_scale = Vector2(scroll, 1)
	layer.repeat_size = Vector2(texture.get_width(), 0)
	layer.repeat_times = ceili(get_viewport_rect().size.x / texture.get_width()) + 2
	layer.z_index = depth
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	layer.add_child(sprite)
	add_child(layer)


func light_up(star: Node) -> void:
	star.get_node("Unlit").hide()
	star.get_node("Lit").show()


# Draw a line to each new star you land on
func trace_path() -> void:
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		var star := hit.get_collider() as Node2D
		if star and hit.get_normal().y < -0.5 and star.is_in_group("stars") and not star.has_meta("visited"):
			star.set_meta("visited", true)
			path.add_point(star.position)
			light_up(star)


func add_star(pos: Vector2) -> void:
	var star := STAR.instantiate()
	star.position = pos
	star.add_to_group("stars")
	add_child(star)
