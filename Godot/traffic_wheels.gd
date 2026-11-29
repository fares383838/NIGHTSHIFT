extends RefCounted
## Mesh origins sit on the wheel hubs. Steering and roll use separate pivots.

const NAMES := ["TrafficWheelFL", "TrafficWheelFR", "TrafficWheelRL", "TrafficWheelRR"]
var hubs: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []


func _init(vehicle: Node3D) -> void:
	for wheel_name in NAMES:
		var wheel := vehicle.find_child(wheel_name, true, false) as MeshInstance3D
		assert(wheel != null, "Missing traffic wheel " + wheel_name)
		if wheel == null:
			return
		var parent := wheel.get_parent_node_3d()
		var hub := Node3D.new()
		hub.name = wheel_name + "Hub"
		parent.add_child(hub)
		hub.position = wheel.position
		wheel.reparent(hub, false)
		wheel.position = Vector3.ZERO
		hubs.append(hub)
		wheels.append(wheel)


func animate(body: RefCounted) -> void:
	for index in range(wheels.size()):
		hubs[index].rotation.y = -body.steering_angles[index] if index < 2 else 0.0
		wheels[index].rotation.x = body.wheel_angles[index]
