extends Node2D

const STAR := preload("res://Assets/star.tscn")

@export var start_speed := 25.0
@export var speed_gain := 10   # added every second
@export var max_speed := 300.0

var scroll_speed := 0.0
var last_star := Vector2(60, 180)
var camera: Camera2D

@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	scroll_speed = start_speed
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)
	add_star(last_star)
	player.position = last_star + Vector2(0, -10)


func _physics_process(delta: float) -> void:
	var view := get_viewport_rect().size
	scroll_speed = min(scroll_speed + speed_gain * delta, max_speed)
	camera.position.x += scroll_speed * delta

	# Spawn stars ahead, always within jumping distance of the last one
	while last_star.x < camera.position.x + view.x + 100:
		last_star.x += randf_range(55, 80)
		last_star.y = clamp(last_star.y + randf_range(-30, 30), 80, view.y - 40)
		add_star(last_star)

	# Remove stars that scrolled away
	for star in get_tree().get_nodes_in_group("stars"):
		if star.position.x < camera.position.x - 40:
			star.queue_free()

	# Death: fell off the bottom or left behind
	if player.position.y > view.y + 20 or player.position.x < camera.position.x - 8:
		get_tree().reload_current_scene()


func add_star(pos: Vector2) -> void:
	var star := STAR.instantiate()
	star.position = pos
	star.add_to_group("stars")
	add_child(star)
