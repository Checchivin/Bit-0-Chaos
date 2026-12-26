class_name Actor
extends Node2D
var kind: int = 0
var hp: float = 20
var max_hp: float = 20
var age: float = 0
var shot_timer: float = 1.8
var origin_x: float = 0
var sprite: AnimatedSprite2D
var spec: Dictionary = {}
var passes: int = 0
var beam_phase: String = "idle"
var beam_timer: float = 0
var beam_x: float = 0
var beam_y: float = 0
var beam_hit: bool = false
var boss_phase: String = ""
var boss_timer: float = 0
var summoned: int = 0
var boss_rng := RandomNumberGenerator.new()
var motion_rng := RandomNumberGenerator.new()
var attack: Array[Dictionary] = []
var bursts: int = 0
var move_target: float = 192
var last_escort_path: String = ""
var prism_mode: String = ""
var parts: Array[Dictionary] = []
var colossus_mode: int = 0
var engine_stage: int = 1
var engine_mode: String = "formation"
var boss_wave: int = 10
var attack_speed: float = 1
var attack_interval: float = 1
var art_era: int = 0
func setup(type_value: int, era: int) -> void:
	kind=type_value; art_era=era
	if sprite==null:
		sprite=get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite==null:
		sprite=AnimatedSprite2D.new(); sprite.name="Sprite"; add_child(sprite)
	apply_art(era)
	if kind==3: sprite.scale=Vector2(3,3)

func apply_art(era: int) -> void:
	art_era=era
	sprite.material = Visuals.lighting(era, false)
	sprite.sprite_frames=Visuals.frames(era,Visuals.ENEMY_ART[kind]); sprite.play("idle")
	update_pose()

func update_pose() -> void:
	if kind in [0,1,2] and sprite!=null:
		# Read existing simulation clocks only: pause and rail shifts freeze poses.
		sprite.pause(); sprite.frame=Visuals.chaos_enemy_pose(kind,art_era,age,shot_timer,position.y)
		return
	if art_era<3 or kind not in [8,9,10,11] or sprite==null: return
	sprite.pause(); sprite.frame=Visuals.boss_pose(kind,boss_phase,engine_stage,art_era,age)
	if kind==10 and parts.size()==3 and boss_phase=="recovery" and ScrapColossus.weapons(self).is_empty(): sprite.frame=4 if art_era>=4 else 2

func _process(_delta: float) -> void:
	update_pose()
