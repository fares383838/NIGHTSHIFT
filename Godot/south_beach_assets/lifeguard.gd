extends Node3D
## Static South Beach watch posts; front faces local +X and feet rest at y=0.
## 0: turquoise, 1: coral pink, 2: butter yellow, 3: pale blue.

const MODELS: Array[Mesh] = [
	preload("res://south_beach_assets/lifeguard_turquoise.res"),
	preload("res://south_beach_assets/lifeguard_pink.res"),
	preload("res://south_beach_assets/lifeguard_yellow.res"),
	preload("res://south_beach_assets/lifeguard_pale_blue.res"),
]
const VARIANT_NAMES: Array[String] = ["Turquoise", "Rose", "Soleil", "Brume"]
var _variant: int = 0
var _model: MeshInstance3D

func configure(variant: int = 0) -> void:
	_variant = posmod(variant, MODELS.size())
	if is_instance_valid(_model):
		_apply_mesh()

func _ready() -> void:
	_model = MeshInstance3D.new()
	add_child(_model)
	_apply_mesh()

func _apply_mesh() -> void:
	_model.name = "Lifeguard_" + VARIANT_NAMES[_variant]
	_model.mesh = MODELS[_variant]
