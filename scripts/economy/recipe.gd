class_name Recipe
extends Resource
# Defines a manufacturing or refining recipe.
# Create instances of this as .tres files in the editor.

@export var id: String = ""
@export var display_name: String = ""
@export var inputs: Dictionary = {}      # { resource_id: String -> quantity: int }
@export var output_id: String = ""
@export var output_quantity: int = 1
@export var ticks_required: int = 5      # game ticks to complete one run
@export var required_facility: String = "" # facility type needed to run this recipe
