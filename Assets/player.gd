extends CharacterBody2D

# Tweak these in the Inspector while testing
@export var speed := 110.0
@export var acceleration := 900.0
@export var jump_velocity := -260.0
@export var rise_gravity := 700.0
@export var fall_gravity := 1100.0
@export var coyote_time := 0.05
@export var jump_buffer_time := 0.05

var coyote_timer := 0.0
var buffer_timer := 0.0


func _physics_process(delta: float) -> void:
	# Gravity: fall faster than you rise
	if not is_on_floor():
		var gravity := rise_gravity if velocity.y < 0 else fall_gravity
		velocity.y += gravity * delta

	# Coyote time: can still jump just after leaving a star
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer -= delta

	# Jump buffer: remember a press made just before landing
	if Input.is_action_just_pressed("jump"):
		buffer_timer = jump_buffer_time
	else:
		buffer_timer -= delta

	if buffer_timer > 0 and coyote_timer > 0:
		velocity.y = jump_velocity
		buffer_timer = 0.0
		coyote_timer = 0.0
		# Button already released: do a short hop
		if not Input.is_action_pressed("jump"):
			velocity.y *= 0.5

	# Variable height: letting go early cuts the jump
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= 0.5

	# Left/right, including mid-air
	var direction := Input.get_axis("move_left", "move_right")
	velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)

	move_and_slide()

	# Temporary: restart if you fall off the screen
	if position.y > 200:
		get_tree().reload_current_scene()
