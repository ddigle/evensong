class_name FreshRows
extends RefCounted
## docs/design/gear.md (○): the rows of the stations' windows that what came into the bag unlocked (Crafting.unlocked), till he has had them in view. The
## first silver bar opens seven of the anvil's at once, and most of them below what its window shows. For this run alone: nothing is saved or sent. The first
## look at a bag (a loaded character's; a guest's fills from the host's first inventory) takes what it unlocks as known, and of a station that he has never
## opened and knew nothing of no row is new: all of them would be.

var _inv: Inventory = null
var _seen: int = -1
var _known: Dictionary[StringName, bool] = {}
## The new ones, by recipe, with their stations.
var _fresh: Dictionary[StringName, StringName] = {}
var _met: Dictionary[StringName, bool] = {}


## Whether `r` is one a player of `class_id` is told of: a thing he may make and has a use for. What a station lists by the state of his gear is none (a
## repair, an enchant, a talent), nor what sets a fight.
static func counts(r: Crafting.Recipe, class_id: String) -> bool:
	if not r.allows(class_id) or r.is_repair() or r.enchants() or r.for_him() or r.sets_fight():
		return false
	var base: StringName = Gear.base(r.output) if not r.output.is_empty() else &""
	return not Crafting.OTHERS_WEAPONS.has(base) or base == Combat.class_weapon(class_id)


## What `inv` unlocked since the last look (every tick: only a bag that saw something new is read). Of a bag not looked at before: nothing.
func look(inv: Inventory, class_id: String) -> Array[Crafting.Recipe]:
	var out: Array[Crafting.Recipe] = []
	if inv == null or inv.seen.is_empty() or (inv == _inv and inv.seen.size() == _seen):
		return out
	var first: bool = inv != _inv
	_inv = inv
	_seen = inv.seen.size()
	if first:
		_known.clear()
		_fresh.clear()
		_met.clear()
	for r: Crafting.Recipe in Crafting.recipes():
		if _known.has(r.id) or not counts(r, class_id) or not Crafting.unlocked(r, inv):
			continue
		_known[r.id] = true
		if first:
			_met[r.station] = true
			continue
		out.append(r)
		if _met.has(r.station):
			_fresh[r.id] = r.station
	return out


## His window of a `kind` is open: what comes from now on is new there.
func meet(kind: StringName) -> void:
	_met[kind] = true


func has(r: Crafting.Recipe) -> bool:
	return _fresh.has(r.id)


## How many of station `kind`'s are new.
func count(kind: StringName) -> int:
	return _fresh.values().count(kind)


## He has had these in view.
func read(viewed: Dictionary[StringName, bool]) -> void:
	for id: StringName in viewed:
		_fresh.erase(id)
