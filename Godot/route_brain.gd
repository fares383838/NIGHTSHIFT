extends RefCounted

const EnvironmentBrain = preload("res://environment_brain.gd")
const GROUP_SIZE := 4
var memory
var _seed: int
var _rng := RandomNumberGenerator.new()
# Four bytes per kilometre. Only permutations are recorded, never meshes or
# state snapshots. Keeping them lets the player reverse through any old sector.
var _planned := PackedByteArray()

func reset(session_seed: int) -> void:
	_seed = session_seed
	_planned.clear()

func choose(index: int, order: PackedInt32Array) -> int:
	while _planned.size() <= index:
		var start := _planned.size()
		var offset := start % order.size()
		var candidates := order.slice(offset, offset + GROUP_SIZE)
		if start == 0:
			var first := candidates.find(0)
			if first >= 0:
				candidates.remove_at(first)
				_planned.append(0)
		var previous := -1 if _planned.is_empty() else int(_planned[-1])
		_rng.seed = hash(Vector3i(_seed, start & 0x7fffffff, start >> 31))
		while not candidates.is_empty():
			var weights := PackedFloat32Array()
			var total := 0.0
			for kind in candidates:
				var weight := EnvironmentBrain.weight(kind, previous, memory, _planned.size() <= start + 1)
				weights.append(weight)
				total += weight
			var pick := _rng.randf() * total
			var chosen := 0
			while chosen < candidates.size() - 1 and pick >= weights[chosen]:
				pick -= weights[chosen]
				chosen += 1
			previous = candidates[chosen]
			_planned.append(previous)
			candidates.remove_at(chosen)
	return _planned[index]

