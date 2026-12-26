class_name PlayerShip
extends Node2D

@export var preview_era: int = 0
@export var preview_levels: Array[int] = [0, 0, 0]
@onready var engine: AnimatedSprite2D = %Engine
@onready var hull: AnimatedSprite2D = %Hull
@onready var weapon: AnimatedSprite2D = %Weapon

func _ready() -> void:
	apply_art(preview_era, preview_levels)

func apply_art(era: int, levels: Array = [0, 0, 0]) -> void:
	if not is_instance_valid(engine) or not is_instance_valid(hull) or not is_instance_valid(weapon):
		return
	var safe_levels: Array = levels if levels.size() >= 3 else [0, 0, 0]
	engine.sprite_frames = Visuals.component(era, "engine", int(safe_levels[2]))
	hull.sprite_frames = Visuals.component(era, "player", int(safe_levels[0]))
	weapon.sprite_frames = Visuals.component(era, "weapon", int(safe_levels[1]))
	for layer: AnimatedSprite2D in [engine, hull, weapon]:
		layer.material = Visuals.lighting(era, true)
		layer.play("idle")
	engine.z_index = 0
	hull.z_index = 1
	weapon.z_index = 2

