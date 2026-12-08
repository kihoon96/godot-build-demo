extends SceneTree
## 실행: godot --headless --path . --script res://tests/test_sequencer.gd
## Meng To animate-3d-construction 원칙을 자동으로 검사한다.

const SampleBuilding := preload("res://sample_building.gd")

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures += 1
		print("  FAIL ", msg)


func make() -> Node3D:
	var s := SampleBuilding.build()
	root.add_child(s)
	return s


func snapshot(s: Node3D) -> Array:
	var out := []
	for p in s.pieces:
		out.append([p.node.visible, p.node.transform])
	return out


func same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i][0] != b[i][0] or not a[i][1].is_equal_approx(b[i][1]):
			return false
	return true


func visible_count(s: Node3D) -> int:
	var n := 0
	for p in s.pieces:
		if p.node.visible:
			n += 1
	return n


func colliders_enabled(s: Node3D) -> int:
	var n := 0
	for p in s.pieces:
		for c in p.node.get_children():
			if c is CollisionShape3D and not c.disabled:
				n += 1
	return n


func _initialize() -> void:
	process_frame.connect(run, CONNECT_ONE_SHOT)


func run() -> void:
	print("[1] 로드 직후 = 완성 건물")
	var a := make()
	var total: int = a.pieces.size()
	check(total == 16, "조각 16개 (%d)" % total)
	var finals := []
	for p in a.pieces:
		finals.append([true, p.final])
	check(same(snapshot(a), finals), "progress=1 → 전 조각이 저장된 최종 위치")
	check(not a.scaffold.visible, "완성 상태에서 비계 없음")

	print("[2] 순서: 받쳐주는 것부터")
	var ok_order := true
	for i in range(1, total):
		if a.pieces[i].stage < a.pieces[i - 1].stage or a.pieces[i].start < a.pieces[i - 1].start:
			ok_order = false
	check(ok_order, "단계 순서대로 시작 시점이 증가")
	var first_end_by_stage := {}
	var start_by_stage := {}
	for p in a.pieces:
		first_end_by_stage[p.stage] = maxf(first_end_by_stage.get(p.stage, 0.0), p.end)
		if not start_by_stage.has(p.stage):
			start_by_stage[p.stage] = p.start
	var supported := true
	for st in range(2, 5):
		if start_by_stage[st] < first_end_by_stage[st - 2]:
			supported = false
	check(supported, "두 단계 아래(예: 기초)가 끝나기 전에 그 위(예: 들보)가 시작되지 않음")

	print("[3] 중간 지점 정지 (25/50/99%)")
	var prev := -1
	for p in [0.0, 0.25, 0.5, 0.99]:
		a.seek(p)
		var v := visible_count(a)
		check(v >= prev, "%d%%: 보이는 조각 %d개 (감소 안 함)" % [roundi(p * 100), v])
		prev = v
		check(a.scaffold.visible == (p > 0.0), "%d%%: 비계 표시 %s" % [roundi(p * 100), str(a.scaffold.visible)])
	a.seek(0.0)
	check(visible_count(a) == 0, "0% → 빈 땅")

	print("[4] seek == 재생으로 도착 (프레임률 무관)")
	var b := make()
	var c := make()
	b.play()
	c.play()
	for i in 180:
		b.advance(1.0 / 60.0)
	for i in 55:
		c.advance(1.0 / 17.0)
	var d := make()
	d.seek(b.progress)
	check(same(snapshot(b), snapshot(d)), "60fps 재생 vs seek(%.3f) 동일" % b.progress)
	var e := make()
	e.seek(c.progress)
	check(same(snapshot(c), snapshot(e)), "17fps 재생 vs seek(%.3f) 동일" % c.progress)

	print("[5] 효과음: 정방향 재생 때만, 조각당 1번")
	var f := make()
	var placed := [0]
	var done := [0]
	f.piece_placed.connect(func(_n): placed[0] += 1)
	f.completed.connect(func(): done[0] += 1)
	f.play()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var steps := 0
	while f.playing and steps < 10000:
		f.advance(rng.randf_range(0.001, 0.08))
		steps += 1
	check(placed[0] == total, "무작위 프레임 간격으로 끝까지 재생: 설치음 %d회 (조각 %d)" % [placed[0], total])
	check(done[0] == 1, "completed 1회")
	check(same(snapshot(f), finals), "끝난 뒤 최종 위치와 정확히 같음")
	check(colliders_enabled(f) == total, "완성 후 클릭 판정 전부 켜짐")
	placed[0] = 0
	f.seek(0.3)
	f.seek(0.9)
	f.seek(0.1)
	check(placed[0] == 0, "seek(앞뒤 이동)로는 소리 없음")
	f.seek(0.5)
	var before_half := 0
	for p in f.pieces:
		if p.end > 0.5:
			before_half += 1
	f.play()
	while f.playing:
		f.advance(1.0 / 60.0)
	check(placed[0] == before_half, "50%%부터 이어 재생: 남은 조각 수만큼만 소리 (%d/%d)" % [placed[0], before_half])

	print("[6] 취소")
	var g := make()
	var cancelled := [0]
	g.cancelled.connect(func(): cancelled[0] += 1)
	g.play()
	for i in 120:
		g.advance(1.0 / 60.0)
	check(colliders_enabled(g) < total, "건설 중엔 미설치 조각 클릭 판정 꺼짐 (%d/%d)" % [colliders_enabled(g), total])
	g.cancel()
	check(not g.playing and g.progress == 0.0, "취소 → 정지, 진행도 0")
	check(not g.scaffold.visible and visible_count(g) == 0, "취소 → 비계와 조각 제거")
	check(cancelled[0] == 1, "cancelled 1회")

	print("\n결과: %d개 중 %d개 통과" % [checks, checks - failures])
	quit(1 if failures > 0 else 0)
