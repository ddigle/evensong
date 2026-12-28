class_name TownTones3D
extends RefCounted
## The colours of the river village's finished picture (Town3D): a table of 64 x 64 x 64 for the day, the dusk and the night (lut_*.webp, the
## slices of blue under each other), which the environment's colour correction reads. Between two of them they are mixed, on another thread: a
## tenth of a second's work.

const LOOKS: PackedStringArray = ["day", "dusk", "night"]
const N: int = 64

var table: ImageTexture3D = ImageTexture3D.new()
var _bytes: Array[PackedByteArray] = []
var _made: PackedByteArray = []
var _task: int = -1
var _wants: Vector3 = Vector3(-1, -1, -1)  # which two, and how much of the second
var _has: Vector3 = Vector3(-1, -1, -1)


func _init(folder: String) -> void:
	for l: String in LOOKS:
		var img: Image = (load(folder + "lut_%s.webp" % l) as Image).duplicate() as Image
		img.convert(Image.FORMAT_RGB8)
		_bytes.append(img.get_data())
	table.create(Image.FORMAT_RGB8, N, N, N, false, _slices(_bytes[0]))


## The mixture of the looks `from` and `to`; it is there a few frames later, at once when it is one of the three.
func mix(from: int, to: int, share: float) -> void:
	_wants = Vector3(from, to, share) if share > 0.0 and share < 1.0 else Vector3.ONE * (to if share > 0.0 else from)
	follow()


func follow() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		table.update(_slices(_made))
	if _wants == _has:
		return
	_has = _wants
	if _has.x == _has.y:
		table.update(_slices(_bytes[int(_has.x)]))
	else:
		_task = WorkerThreadPool.add_task(_mix.bind(_bytes[int(_has.x)], _bytes[int(_has.y)], int(_has.z * 256.0)))


func _mix(a: PackedByteArray, b: PackedByteArray, k: int) -> void:
	var out: PackedByteArray = a.duplicate()
	for i: int in a.size():
		if a[i] != b[i]:
			out[i] = a[i] + ((b[i] - a[i]) * k >> 8)
	_made = out


## Before it goes: nobody else waits for the thread.
func leave() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_has = Vector3(-1, -1, -1)


static func _slices(b: PackedByteArray) -> Array[Image]:
	var out: Array[Image] = []
	for i: int in N:
		out.append(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, b.slice(i * N * N * 3, (i + 1) * N * N * 3)))
	return out
