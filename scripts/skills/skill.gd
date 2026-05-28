class_name Skill
extends Resource
# Defines a trainable skill. Create instances as .tres files in the editor.
# Skills are permanent once trained and gate both capability and efficiency.

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var category: String = ""  # "piloting", "mining", "refining", "navigation", "trade", "engineering"
@export var max_level: int = 5
@export var base_training_time: float = 300.0   # seconds to train level 1
@export var training_multiplier: float = 4.0    # each level takes this many times longer than the last
@export var prerequisites: Array[String] = []   # skill ids that must be trained first

# What each level unlocks or improves - keys are arbitrary, checked by game systems
# e.g. [{"mining_yield": 0.1}, {"mining_yield": 0.2}, ...]
@export var level_effects: Array[Dictionary] = []

func get_training_time(target_level: int) -> float:
	# Returns seconds needed to train from (target_level - 1) to target_level
	return base_training_time * pow(training_multiplier, target_level - 1)

func get_effect_at_level(level: int, effect_key: String) -> Variant:
	if level <= 0 or level > level_effects.size():
		return null
	return level_effects[level - 1].get(effect_key, null)
