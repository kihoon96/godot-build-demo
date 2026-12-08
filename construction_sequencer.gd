class_name ConstructionSequencer
extends Node3D
## 건물이 단계별로 지어지는 연출 (Godot 4).
##
## 사용법
## - 이 노드의 자식 순서 = 단계 순서. 예: Foundation, Columns, Beams, Walls, Roof
##   (받쳐주는 것부터 위로 쌓이게 순서를 정한다)
## - 각 단계 노드의 자식 Node3D 하나하나가 "조각"이다.
## - 에디터에 배치한 조각 위치가 최종 위치(기준)다. 연출은 그 위치로 "도착"할 뿐이다.
##
## 원칙
## - 모든 상태는 progress(0~1) 하나로 결정된다. 중간으로 seek 해도 재생해서 도착한 것과 같다.
## - progress == 1 이면 모든 조각이 저장된 최종 Transform 과 정확히 같다(그림자·클릭 판정 동일).
## - piece_placed 는 정방향 재생으로 조각의 설치 시점을 지날 때만 나온다(seek·역방향은 조용).
## - 비계(scaffold)는 0 < progress < 1 일 때만 보인다. 완료·취소 시 사라진다.

signal piece_placed(piece: Node3D)
signal completed
signal cancelled

## 0 = 빈 땅, 1 = 완성. 인스펙터/코드에서 바꾸면 seek(조용히 이동)로 처리된다.
@export_range(0.0, 1.0, 0.001) var progress: float = 1.0:
	get:
		return _progress
	set(value):
		_set_progress(value, true)
## 0 → 1 까지 걸리는 시간(초)
@export var duration: float = 6.0
## 다음 단계가 앞 단계가 끝나기 전에 시작하는 비율 (0 = 완전히 순차)
@export_range(0.0, 0.9) var stage_overlap: float = 0.2
## 한 단계 안의 조각끼리 겹치는 비율 (0 = 하나씩, 0.9 = 거의 동시)
@export_range(0.0, 0.95) var piece_overlap: float = 0.6
## 조각이 얼마나 위에서 내려오는지(m)
@export var drop_height: float = 1.5
## 진행 중에만 보이는 비계·먼지 등(선택)
@export var scaffold: Node3D

var playing := false
var _progress := 1.0
## [{node, final: Transform3D, start: float, end: float, stage: int}]
var pieces: Array[Dictionary] = []


func _ready() -> void:
	rebuild()


## 자식 구조를 다시 읽는다. 조각 배치를 코드로 바꾼 뒤 progress = 1 상태에서 호출.
func rebuild() -> void:
	pieces.clear()
	var stages: Array[Node3D] = []
	for c in get_children():
		if c is Node3D and c != scaffold:
			stages.append(c)
	var n := stages.size()
	if n == 0:
		return
	var stage_len := 1.0 / (n - (n - 1) * stage_overlap)
	for i in n:
		var stage_start := i * stage_len * (1.0 - stage_overlap)
		var parts: Array[Node3D] = []
		for p in stages[i].get_children():
			if p is Node3D:
				parts.append(p)
		var m := parts.size()
		if m == 0:
			continue
		var piece_len := stage_len / (m - (m - 1) * piece_overlap)
		for j in m:
			var s := stage_start + j * piece_len * (1.0 - piece_overlap)
			pieces.append({
				"node": parts[j],
				"final": parts[j].transform,
				"start": s,
				"end": minf(s + piece_len, 1.0),
				"stage": i,
			})
	_apply()


func play() -> void:
	if progress >= 1.0:
		_set_progress(0.0, true)
	playing = true


func pause() -> void:
	playing = false


## 조용히 이동(효과음 없음). 저장/로드, 스크럽, 디버그용.
func seek(value: float) -> void:
	_set_progress(value, true)


## 짓다가 취소: 빈 땅으로 되돌리고 비계 제거.
func cancel() -> void:
	playing = false
	_set_progress(0.0, true)
	cancelled.emit()


## 재생으로 진행(효과음 있음). _process 가 쓰지만 서버 틱 등에서 직접 불러도 된다.
func advance(delta: float) -> void:
	if duration <= 0.0:
		_set_progress(1.0, false)
	else:
		_set_progress(progress + delta / duration, false)


func _process(delta: float) -> void:
	if playing:
		advance(delta)


func _set_progress(value: float, silent: bool) -> void:
	var prev := _progress
	_progress = clampf(value, 0.0, 1.0)
	if pieces.is_empty():
		return
	_apply()
	if silent or progress <= prev:
		return
	for p in pieces:
		if prev < p.end and p.end <= progress:
			piece_placed.emit(p.node)
	if progress >= 1.0:
		playing = false
		completed.emit()


func _apply() -> void:
	if scaffold:
		scaffold.visible = progress > 0.0 and progress < 1.0
	for p in pieces:
		var node: Node3D = p.node
		var t := 0.0
		if p.end > p.start:
			t = clampf((progress - p.start) / (p.end - p.start), 0.0, 1.0)
		elif progress >= p.end:
			t = 1.0
		if progress >= 1.0:
			t = 1.0
		node.visible = t > 0.0
		if t >= 1.0:
			node.transform = p.final  # 최종 위치는 저장값 그대로(오차 없음)
		else:
			var e := 1.0 - pow(1.0 - t, 3.0)  # ease-out cubic
			var xf: Transform3D = p.final
			xf.origin += Vector3.UP * drop_height * (1.0 - e)
			xf.basis = xf.basis * Basis.from_scale(Vector3.ONE * lerpf(0.85, 1.0, e))
			node.transform = xf
		_set_colliders(node, t >= 1.0)


## 자리 잡기 전에는 클릭/충돌 판정이 없게.
func _set_colliders(node: Node, enabled: bool) -> void:
	for c in node.get_children():
		if c is CollisionShape3D:
			c.disabled = not enabled
	if node is CollisionShape3D:
		node.disabled = not enabled
