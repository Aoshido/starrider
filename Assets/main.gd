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
var path := PackedVector2Array()   # stars landed on, in order
var notes: Array[AudioStreamWAV] = []
var game_over := false
var restart_delay := 0.5
var star_sound: AudioStreamPlayer
var fall_sound: AudioStreamPlayer
var music: AudioStreamPlayer

@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	if OS.is_debug_build():
		add_child(preload("res://Assets/debug_overlay.gd").new())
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
	star_sound = make_sound(null, -6)
	for step in [0, 2, 4, 7, 9]:
		notes.append(make_shepard(step))
	fall_sound = make_sound(preload("res://Assets/fall.wav"), -18)
	music = make_sound(preload("res://Assets/music.wav"), -10)
	music.play()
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
	music.stop()
	fall_sound.play()
	player.set_physics_process(false)

	var layer := CanvasLayer.new()
	add_child(layer)

	for texture in [BG, BG_STARS]:
		var background := Sprite2D.new()
		background.texture = texture
		background.centered = false
		layer.add_child(background)

	var lines := Node2D.new()
	var dots := Node2D.new()
	layer.add_child(lines)
	layer.add_child(dots)

	var points := path
	if points.size() > 0:
		var low := points[0]
		var high := points[0]
		for p in points:
			low = low.min(p)
			high = high.max(p)
		var area := (high - low).max(Vector2.ONE)
		var step: float = min(0.25, 2.5 / points.size())
		var reveal := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		reveal.tween_interval(0.6)
		var previous := Vector2.ZERO

		for i in points.size():
			var pos := Vector2(40, 50) + (points[i] - low) / area * (view - Vector2(80, 100))
			if i > 0:
				reveal.tween_callback(add_segment.bind(lines, previous, pos, step, 0))
				reveal.tween_interval(step)
			reveal.tween_callback(add_dot.bind(dots, pos, i))
			previous = pos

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
			if path.size() > 0:
				add_segment(self, path[-1], star.position, 0.15, -1)
			path.append(star.position)
			light_up(star)
			burst(self, star.position)
			pop(star.get_node("Lit"))
			play_star_note(path.size() - 1)


func play_star_note(count: int) -> void:
	star_sound.stream = notes[count % notes.size()]
	star_sound.play()


# Shepard tone: the same note in 6 octaves, loud in the middle and faint at the ends,
# so a repeating scale seems to rise forever
func make_shepard(semitones: int) -> AudioStreamWAV:
	var rate := 22050
	var samples := int(rate * 0.25)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / rate
		var value := 0.0
		for octave in 6:
			var height := octave + semitones / 12.0
			var weight := 0.5 - 0.5 * cos(TAU * height / 6.0)
			value += sin(TAU * 65.41 * pow(2.0, height) * t) * weight
		var envelope := exp(-t * 12.0) * minf(t * 200.0, 1.0)
		data.encode_s16(i * 2, int(value / 3.0 * envelope * 26000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# A path segment that draws itself: a soft pulsing glow plus a bright core
func add_segment(parent: Node, from: Vector2, to: Vector2, duration: float, depth: int) -> void:
	for style in [[5.0, Color(1.0, 0.68, 0.29, 0.35)], [1.0, Color("fffdf0")]]:
		var line := Line2D.new()
		line.width = style[0]
		line.default_color = style[1]
		line.z_index = depth
		line.add_point(from)
		line.add_point(from)
		parent.add_child(line)

		var grow := line.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		grow.tween_method(func(p: Vector2): line.set_point_position(1, p), from, to, duration)

		if line.width > 1.0:
			var pulse := line.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
			pulse.tween_property(line, "modulate:a", 0.3, 0.6)
			pulse.tween_property(line, "modulate:a", 1.0, 0.6)


# A little explosion of sparks
func burst(parent: Node, pos: Vector2) -> void:
	var sparks := CPUParticles2D.new()
	sparks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sparks.position = pos
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 14
	sparks.lifetime = 0.5
	sparks.spread = 180.0
	sparks.gravity = Vector2.ZERO
	sparks.initial_velocity_min = 20.0
	sparks.initial_velocity_max = 60.0
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.0
	sparks.color = Color("ffe17d")
	sparks.finished.connect(sparks.queue_free)
	parent.add_child(sparks)


# Quick grow-and-settle
func pop(node: Node2D) -> void:
	var normal := node.scale
	node.scale = normal * 1.6
	var tween := node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(node, "scale", normal, 0.25).set_trans(Tween.TRANS_BACK)


func add_dot(parent: Node, pos: Vector2, index: int) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://Assets/StarRiderAssets.png")
	atlas.region = Rect2(16 * 3, 0, 16, 16)
	var dot := Sprite2D.new()
	dot.texture = atlas
	dot.position = pos
	parent.add_child(dot)
	pop(dot)
	twinkle(dot)
	burst(parent, pos)
	play_star_note(index)


# A soft halo plus a slow flicker, different for every star
func twinkle(dot: Sprite2D) -> void:
	var halo := Sprite2D.new()
	halo.texture = dot.texture
	halo.scale = Vector2(1.4, 1.4)
	halo.modulate = Color(1.0, 0.75, 0.35, 0.25)
	halo.show_behind_parent = true
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = glow
	dot.add_child(halo)

	var bright := randf_range(0.75, 1.0)
	var speed := randf_range(0.3, 0.9)
	var flicker := dot.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
	flicker.tween_property(dot, "modulate:a", bright * 0.45, speed)
	flicker.tween_property(dot, "modulate:a", bright, speed)


func make_sound(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = volume
	add_child(sound)
	return sound


func add_star(pos: Vector2) -> void:
	var star := STAR.instantiate()
	star.position = pos
	star.add_to_group("stars")
	add_child(star)
