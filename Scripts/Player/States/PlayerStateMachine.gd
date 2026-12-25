class_name PlayerStateMachine
extends Node

@export var initial_state: PlayerState

var current_state: PlayerState
var states: Dictionary = {}

func _ready() -> void:
	await owner.ready
	for child in get_children():
		if child is PlayerState:
			states[child.name.to_lower()] = child
			child.player = owner
			child.state_machine = self

	if initial_state:
		current_state = initial_state
		current_state.enter()

func _physics_process(delta: float) -> void:
	if current_state:
		current_state.physics_update(delta)

func _unhandled_input(event: InputEvent) -> void:
	if current_state:
		current_state.handle_input(event)

func transition_to(target_state_name: String, data: Dictionary = {}) -> void:
	var key = target_state_name.to_lower()
	if not states.has(key):
		push_warning("State not found: " + target_state_name)
		return

	# Note: we allow re-entering the same state (e.g. leaping from one ledge to another)
	if current_state:
		current_state.exit()

	current_state = states[key]
	current_state.enter(data)

func is_in_state(state_name: String) -> bool:
	return current_state != null and current_state.name.to_lower() == state_name.to_lower()
