extends Node3D
## 조작: Space 재생/일시정지 · 1/2/3 = 25%/50%/99% 로 이동 · 0 = 완성 · C = 취소
## --capture 인자로 실행하면 25/50/99/100% 스크린샷을 user:// 에 저장하고 종료한다.

const SampleBuilding := preload("res://sample_building.gd")

var seq: Node3D
var label: Label
var placed_count := 0


func _ready() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(8.5, 6.5, 9.5)
	add_child(cam)
	cam.look_at(Vector3(0, 1.8, 0))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.75, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.5, 0.3)
	plane.material = gm
	ground.mesh = plane
	add_child(ground)

	seq = SampleBuilding.build()
	add_child(seq)
	seq.piece_placed.connect(_on_piece_placed)
	seq.completed.connect(func(): print("completed"))

	label = Label.new()
	label.position = Vector2(12, 10)
	label.add_theme_font_size_override("font_size", 22)
	add_child(label)

	if "--capture" in OS.get_cmdline_user_args():
		_capture()
	else:
		seq.play()


func _process(_delta: float) -> void:
	label.text = "건설 진행도 %d%%   설치음 %d회   [Space 재생  1/2/3 25·50·99%%  0 완성  C 취소]" % [roundi(seq.progress * 100), placed_count]


func _on_piece_placed(_piece: Node3D) -> void:
	placed_count += 1  # 여기서 효과음을 재생하면 된다(정방향 재생 때만 호출됨)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				if seq.playing:
					seq.pause()
				else:
					seq.play()
			KEY_1: seq.seek(0.25)
			KEY_2: seq.seek(0.5)
			KEY_3: seq.seek(0.99)
			KEY_0: seq.seek(1.0)
			KEY_C: seq.cancel()


func _capture() -> void:
	for p in [0.25, 0.5, 0.99, 1.0]:
		seq.seek(p)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "user://build_%03d.png" % roundi(p * 100)
		img.save_png(path)
		print("saved ", ProjectSettings.globalize_path(path))
	get_tree().quit()
