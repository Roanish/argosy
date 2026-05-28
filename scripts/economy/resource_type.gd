class_name ResourceType
extends Resource
# Defines a type of resource that exists in the world.
# Create instances of this as .tres files in the editor.

@export var id: String = "titanium_ore"
@export var display_name: String = "Titanium Ore"
@export var base_value: float = 1.0      # base credits per unit
@export var category: String = "raw"    # "raw", "refined", "manufactured"
@export var stack_size: int = 100        # max units per cargo slot
@export var mass_per_unit: float = 1.0   # affects vehicle load limits
@export var icon: Texture2D
@export var color: Color = Color.WHITE          # used for field glow, HUD labels, etc.
@export var spawn_weight: float = 1.0           # relative frequency as a harvestable field
