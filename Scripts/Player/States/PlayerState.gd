class_name PlayerState
extends Node

var player: CharacterBody3D
var state_machine: PlayerStateMachine

# Called once when switching INTO this state
func enter(_data: Dictionary = {}) -> void:
	pass

# Called once when switching OUT OF this state
func exit() -> void:
	pass

# Runs inside _physics_process while this state is active
func physics_update(_delta: float) -> void:
	pass

# Runs inside _unhandled_input while this state is active
func handle_input(_event: InputEvent) -> void:
	pass

# Text shown on your HUD state label
func get_hud_name() -> String:
	return name
