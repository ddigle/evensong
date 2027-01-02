class_name DeepWork
extends RefCounted
## Builds a wide dungeon's picture on the other threads (Deep3D): all of it when somebody comes in (first()), and what an edit of the world changes in three
## steps while the game goes on (begin(), follow()). Nobody changes the plan while a step runs; nothing of the old picture goes before all of the new is there.

## IMPL (measured 12-28): so many threads at once. They share the plan and the shape, and with more of them they wait for each other: on 32 it took four
## times as long as on four.
const THREADS: int = 4

enum Step {IDLE, GROUND, LOTS, AIR}

## IMPL: how far (tiles) from a changed one the picture may be another: to the west and north, and how many tiles in all. A rock's height goes by the floors
## north of it, a long wall by its neighbours.
const SHAPE: Rect2i = Rect2i(-6, -6, 13, 17)
const ROCK: Rect2i = Rect2i(-7, -6, 15, 17)  # SHAPE and the tiles beside it, whose sides end on it
## Where ore stands on a crest goes by the rock before it (DeepVeins): it alone reaches farther north.
const CREST: Rect2i = Rect2i(-7, -6 - DeepVeins.CREST_BEFORE, 15, DeepVeins.CREST_BEFORE + 1)
const FLOOR: Rect2i = Rect2i(-DeepGround.NEAR, -DeepGround.NEAR, 2 * DeepGround.NEAR + 1, 2 * DeepGround.NEAR + 1)
const THINGS: Rect2i = Rect2i(-7, -1, 14, 12)
const LITTLE: Rect2i = Rect2i(-2, -4, 5, 7)

var plan: DeepPlan
var shape: DeepShape
var ways: DeepWays
var ground: DeepGround
var land: DeepLand
var lots: Dictionary[Vector2i, DeepLot] = {}
## What the last step made: the lots with what is new in them, and all the rest of it.
var fresh: Array[DeepLot] = []
var air: DeepAir
var teeth: DeepBag
var ask: Image
var more: Image
var step: Step = Step.IDLE
var _task: int = -1
var _shapes: Array[Rect2i] = []
var _grounds: Array[Rect2i] = []


func _init(p_plan: DeepPlan, relief: Image) -> void:
	plan = p_plan
	shape = DeepShape.new(plan, relief)
	land = DeepLand.new(plan)


## All of it by `threads` threads, and waits for it; not `soon`: after what else there is to do for them.
func first(threads: int = THREADS, soon: bool = true) -> void:
	DeepPieces.load_all()
	shape.measure()
	var paths: int = WorkerThreadPool.add_task(func() -> void: ways = DeepWays.new(plan), soon)
	var depth: int = WorkerThreadPool.add_task(land.measure, soon)
	var rows: Vector2i = shape.rows()
	_all(func(y: int) -> void: shape.swell(Rect2i(0, y, plan.size.x + 1, 1)), plan.size.y + 1, threads, soon)
	_all(func(i: int) -> void: shape.lay(Rect2i(-DeepShape.PAST - 1, rows.x + i, plan.size.x + 2 * DeepShape.PAST + 2, 1)), rows.y - rows.x, threads, soon)
	WorkerThreadPool.wait_for_task_completion(paths)
	WorkerThreadPool.wait_for_task_completion(depth)
	plan.spots = DeepSpots.new(plan, ways)
	ground = DeepGround.new(plan, ways)
	_all(func(y: int) -> void: ground.lay(Rect2i(0, y, plan.size.x, 1)), plan.size.y, threads, soon)
	var from: Vector2i = DeepLot.of(-Vector2i.ONE * DeepShape.PAST)
	var to: Vector2i = DeepLot.of(plan.size + Vector2i.ONE * (DeepShape.PAST - 1))
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			fresh.append(DeepLot.new(Vector2i(x, y)))
	_all(_lot, fresh.size(), threads, soon)
	_keep()
	_last()


static func _all(what: Callable, n: int, threads: int, soon: bool) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(what, n, threads, soon))


func _lot(i: int) -> void:
	fresh[i].build(plan, shape, ground)


func _keep() -> void:
	for l: DeepLot in fresh:
		if lots.has(l.square):
			lots[l.square].take(l)
		else:
			lots[l.square] = l


func _last() -> void:
	var all: Array[DeepLot] = []
	all.assign(lots.values())
	air = DeepAir.new(all)
	var lamps: Array[DeepLamps.Lamp] = []
	for l: DeepLot in all:
		lamps.append_array(l.lamps)
	land.paint(lamps)
	teeth = land.teeth()
	ask = ground.picture(ground.ask)
	more = ground.picture(ground.more)


## Takes what the world has edited (DeepPlan.changed) and begins to build, if any of it shows. Only when idle. False: more than `most` tiles of rock have come or
## gone; it builds nothing, and is right no longer.
func begin(cells: Array[Vector2i], most: int = 1 << 30) -> bool:
	var parts: Dictionary[Vector2i, int] = {}
	_shapes.clear()
	_grounds.clear()
	for c: Vector2i in cells:
		match plan.take(c):
			DeepPlan.News.ROCK:
				_shapes.append(Rect2i(SHAPE.position + c, SHAPE.size))
				_grounds.append(Rect2i(FLOOR.position + c, FLOOR.size))
				_dirty(parts, Rect2i(ROCK.position + c, ROCK.size), DeepLot.ROCK)
				_dirty_crests(parts, Rect2i(CREST.position + c, CREST.size))
				_dirty(parts, Rect2i(FLOOR.position + c, FLOOR.size), DeepLot.FLOOR)
				_dirty(parts, Rect2i(THINGS.position + c, THINGS.size), DeepLot.THINGS)
			DeepPlan.News.LITTLE:
				_grounds.append(Rect2i(FLOOR.position + c, FLOOR.size))
				_dirty(parts, Rect2i(LITTLE.position + c, LITTLE.size), DeepLot.FLOOR | DeepLot.THINGS)
	if not cells.is_empty() and plan.opened():
		_dirty(parts, plan.buried.at, DeepLot.FLOOR | DeepLot.THINGS)
	if _shapes.size() > most:
		return false
	if parts.is_empty():
		return true
	fresh = []
	for k: Vector2i in parts:
		if lots.has(k):
			fresh.append(DeepLot.new(k, parts[k]))
	step = Step.GROUND
	_task = WorkerThreadPool.add_task(_ground, true)
	return true


static func _dirty(parts: Dictionary[Vector2i, int], area: Rect2i, part: int) -> void:
	var from: Vector2i = DeepLot.of(area.position)
	var to: Vector2i = DeepLot.of(area.end - Vector2i.ONE)
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var had: int = parts.get(Vector2i(x, y), 0)
			parts[Vector2i(x, y)] = had | part


func _dirty_crests(parts: Dictionary[Vector2i, int], area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if plan.ore(x, y) > 0 and DeepVeins.on_crest(plan, x, y):
				_dirty(parts, Rect2i(x, y, 1, 1), DeepLot.ROCK)


func _ground() -> void:
	if not _shapes.is_empty():
		shape.measure()
		land.measure()
	for r: Rect2i in _shapes:
		shape.swell(r.grow(1))
	for r: Rect2i in _shapes:
		shape.lay(r)
	for r: Rect2i in _grounds:
		ground.lay(r)


## Once a frame: true when all that was begun is there.
func follow() -> bool:
	match step:
		Step.GROUND:
			if WorkerThreadPool.is_task_completed(_task):
				WorkerThreadPool.wait_for_task_completion(_task)
				step = Step.LOTS
				_task = WorkerThreadPool.add_group_task(_lot, fresh.size(), THREADS, true)
		Step.LOTS:
			if WorkerThreadPool.is_group_task_completed(_task):
				WorkerThreadPool.wait_for_group_task_completion(_task)
				_keep()
				step = Step.AIR
				_task = WorkerThreadPool.add_task(_last, true)
		Step.AIR:
			if WorkerThreadPool.is_task_completed(_task):
				WorkerThreadPool.wait_for_task_completion(_task)
				step = Step.IDLE
				return true
	return false


## What was begun, to its end, and waits for it.
func finish() -> void:
	while step != Step.IDLE:
		match step:
			Step.LOTS:
				WorkerThreadPool.wait_for_group_task_completion(_task)
				_keep()
				_last()
				step = Step.IDLE
			Step.GROUND:
				WorkerThreadPool.wait_for_task_completion(_task)
				_task = WorkerThreadPool.add_group_task(_lot, fresh.size(), THREADS, true)
				step = Step.LOTS
			Step.AIR:
				WorkerThreadPool.wait_for_task_completion(_task)
				step = Step.IDLE


## Before it goes: nobody else waits for the threads.
func leave() -> void:
	if step == Step.LOTS:
		WorkerThreadPool.wait_for_group_task_completion(_task)
	elif step != Step.IDLE:
		WorkerThreadPool.wait_for_task_completion(_task)
	step = Step.IDLE
