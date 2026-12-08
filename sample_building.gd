extends RefCounted
## 데모·테스트용 상자 건물. 실제 게임에서는 에디터에서 파츠 모델을 단계 노드 아래에 배치하면 된다.

const Sequencer := preload("res://construction_sequencer.gd")


static func build() -> Node3D:
	var seq: Node3D = Sequencer.new()
	seq.name = "House"

	var foundation := _stage(seq, "Foundation")
	_box(foundation, "Slab", Vector3(6.0, 0.3, 4.0), Vector3(0, 0.15, 0), Color(0.55, 0.55, 0.55))

	var columns := _stage(seq, "Columns")
	for x in [-2.85, 2.85]:
		for z in [-1.85, 1.85]:
			_box(columns, "Col", Vector3(0.3, 3.0, 0.3), Vector3(x, 1.8, z), Color(0.45, 0.3, 0.2))

	var beams := _stage(seq, "Beams")
	for z in [-1.85, 1.85]:
		_box(beams, "BeamX", Vector3(6.0, 0.3, 0.3), Vector3(0, 3.45, z), Color(0.5, 0.35, 0.22))
	for x in [-2.85, 2.85]:
		_box(beams, "BeamZ", Vector3(0.3, 0.3, 3.4), Vector3(x, 3.45, 0), Color(0.5, 0.35, 0.22))

	var walls := _stage(seq, "Walls")
	_box(walls, "WallBack", Vector3(5.4, 3.0, 0.15), Vector3(0, 1.8, -1.85), Color(0.85, 0.8, 0.7))
	_box(walls, "WallLeft", Vector3(0.15, 3.0, 3.4), Vector3(-2.85, 1.8, 0), Color(0.85, 0.8, 0.7))
	_box(walls, "WallRight", Vector3(0.15, 3.0, 3.4), Vector3(2.85, 1.8, 0), Color(0.85, 0.8, 0.7))
	_box(walls, "WallFrontL", Vector3(2.0, 3.0, 0.15), Vector3(-1.7, 1.8, 1.85), Color(0.85, 0.8, 0.7))
	_box(walls, "WallFrontR", Vector3(2.0, 3.0, 0.15), Vector3(1.7, 1.8, 1.85), Color(0.85, 0.8, 0.7))

	var roof := _stage(seq, "Roof")
	var left := _box(roof, "RoofL", Vector3(3.6, 0.2, 4.6), Vector3(-1.55, 4.35, 0), Color(0.6, 0.2, 0.15))
	left.rotation.z = deg_to_rad(28)
	var right := _box(roof, "RoofR", Vector3(3.6, 0.2, 4.6), Vector3(1.55, 4.35, 0), Color(0.6, 0.2, 0.15))
	right.rotation.z = deg_to_rad(-28)

	# 비계: 진행 중에만 보이는 얇은 기둥들
	var scaffold := Node3D.new()
	scaffold.name = "Scaffold"
	for x in [-3.4, 3.4]:
		for z in [-2.4, 2.4]:
			_mesh(scaffold, Vector3(0.08, 4.8, 0.08), Vector3(x, 2.4, z), Color(0.9, 0.75, 0.1))
	seq.add_child(scaffold)
	seq.scaffold = scaffold
	return seq


static func _stage(parent: Node3D, stage_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = stage_name
	parent.add_child(n)
	return n


## 클릭 판정을 가진 조각(StaticBody3D + 메시 + 충돌)
static func _box(parent: Node3D, piece_name: String, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = piece_name
	body.position = pos
	_mesh(body, size, Vector3.ZERO, color)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


static func _mesh(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
