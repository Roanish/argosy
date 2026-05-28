extends Node
# Autoload: SkillTree
# Manages the player's trained skills and training queue.
# One skill trains at a time on the real clock.

var trained_levels: Dictionary = {}    # skill_id -> current level (int)
var training_queue: Array[String] = [] # ordered list of skill_ids to train
var _training_elapsed: float = 0.0
var _current_skill: Skill = null
var _current_target_level: int = 0

# Registry of all skill resources, populated on startup
var all_skills: Dictionary = {}  # skill_id -> Skill

signal training_started(skill_id: String, duration: float)
signal training_completed(skill_id: String, new_level: int)
signal queue_changed()

func _ready() -> void:
	_load_skills()

func _load_skills() -> void:
	# Load all .tres skill definitions from the skills/data folder
	var dir := DirAccess.open("res://data/skills/")
	if dir:
		dir.list_dir_begin()
		var file := dir.get_next()
		while file != "":
			if file.ends_with(".tres"):
				var skill := load("res://data/skills/" + file) as Skill
				if skill:
					all_skills[skill.id] = skill
			file = dir.get_next()

func _process(delta: float) -> void:
	if _current_skill == null:
		_start_next_in_queue()
		return

	_training_elapsed += delta
	var required := _current_skill.get_training_time(_current_target_level)

	if _training_elapsed >= required:
		_complete_current_training()

func get_level(skill_id: String) -> int:
	return trained_levels.get(skill_id, 0)

func has_skill(skill_id: String, min_level: int = 1) -> bool:
	return get_level(skill_id) >= min_level

func can_queue(skill_id: String) -> bool:
	var skill := all_skills.get(skill_id) as Skill
	if not skill:
		return false
	for prereq in skill.prerequisites:
		if get_level(prereq) < 1:
			return false
	return get_level(skill_id) < skill.max_level

func queue_skill(skill_id: String) -> void:
	if can_queue(skill_id) and skill_id not in training_queue:
		training_queue.append(skill_id)
		queue_changed.emit()
		if _current_skill == null:
			_start_next_in_queue()

func dequeue_skill(skill_id: String) -> void:
	training_queue.erase(skill_id)
	queue_changed.emit()

func get_training_progress() -> float:
	# Returns 0.0 - 1.0 progress on current skill
	if _current_skill == null:
		return 0.0
	var required := _current_skill.get_training_time(_current_target_level)
	return clampf(_training_elapsed / required, 0.0, 1.0)

func get_skill_effect(skill_id: String, effect_key: String) -> Variant:
	var skill := all_skills.get(skill_id) as Skill
	if not skill:
		return null
	return skill.get_effect_at_level(get_level(skill_id), effect_key)

func _start_next_in_queue() -> void:
	if training_queue.is_empty():
		return
	var next_id: String = training_queue[0]
	var skill := all_skills.get(next_id) as Skill
	if not skill or not can_queue(next_id):
		training_queue.pop_front()
		queue_changed.emit()
		return
	_current_skill = skill
	_current_target_level = get_level(next_id) + 1
	_training_elapsed = 0.0
	training_started.emit(next_id, skill.get_training_time(_current_target_level))

func _complete_current_training() -> void:
	trained_levels[_current_skill.id] = _current_target_level
	training_completed.emit(_current_skill.id, _current_target_level)
	training_queue.pop_front()
	queue_changed.emit()
	_current_skill = null
	_start_next_in_queue()
