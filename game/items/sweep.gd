class_name Sweep
extends RefCounted
## What the merchant's one key sells (Main.shop_sweep; ○ docs/design/gear.md): all that was picked up outside (herbs, mushrooms, logs) but for what is to be
## kept. Counted on the first press and shown, sold on the second: he sells nothing back. Each stack goes as a Shift+click on it (Shop.sell, in a session a
## SELL request), so the price, the day's money and the host's checks are that click's. A stack is sold whole or left whole.

## Why all there is of it stays (`why`, the first of them that was met).
const WHY_NONE: String = "nothing picked up to sell"
const WHY_STAYS: String = "all of it is to stay"
const WHY_PINNED: String = "the recipe on the screen takes it"
const WHY_ASKED: String = "a villager asked for it"
const WHY_TOWER: String = "the bell tower waits for it"
const WHY_MIST: String = "the herbalist's mist is made of it"
const WHY_FINE: String = "the finer ones stay"

## The slots it takes from in the bag's order, how many of each he takes today, what he pays for it all, and how many go by lane (Config.SHOP_LANES).
var slots: Array[int] = []
var counts: Array[int] = []
var money: int = 0
var lanes: Dictionary[StringName, int] = {}
## The day's money is spent before all of it went, and for which lane.
var cut: bool = false
var cut_lane: StringName = &""
var why: String = WHY_NONE


## Whether item `id` is of what grows or lies outside and is sold for a first coin: a log, a herb, a mushroom. Not the stones, the anvil's.
static func picked(id: StringName) -> bool:
	return not Config.STONES.has(id) and (id == &"log" or ItemDB.get_def(id).kind == ItemDB.Kind.GATHERABLE)


## Whether stack `s` is one the key sells, if nothing keeps it: what the player may say is to stay. The finer herbs stay anyway.
static func goes(s: ItemStack) -> bool:
	return s != null and picked(s.id) and s.grade != ItemDB.Grade.FINE


## What goes of bag `inv` on a day of `day` (Shop.still_buys). `kept`: items that stay, and why. `herbs`: so many healing herbs stay too.
static func look(inv: Inventory, day: WorldProgress, kept: Dictionary[StringName, String] = {}, herbs: int = 0) -> Sweep:
	var out: Sweep = Sweep.new()
	var spent: Dictionary[StringName, int] = {}
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		var each: int = Shop.pays_for_stack(s)
		if each <= 0 or not picked(s.id):
			continue
		var stays: String = kept.get(s.id, WHY_FINE if s.grade == ItemDB.Grade.FINE else "")
		if stays.is_empty() and s.id == Config.HERBALIST_MATERIAL_ITEM and herbs > 0:
			herbs -= s.count
			stays = WHY_MIST
		if not stays.is_empty():
			out.why = stays if out.why == WHY_NONE else out.why
			continue
		var lane: StringName = Shop.lane_of(s.id)
		var gone: int = spent.get(lane, 0)
		var n: int = mini(s.count, Shop.takes(maxi(Shop.still_buys(s.id, day) - gone, 0), each))
		if n < s.count:
			out.cut = true
			out.cut_lane = lane
		if n > 0:
			out.slots.append(i)
			out.counts.append(n)
			out.money += n * each
			out.lanes[lane] = out.lanes.get(lane, 0) + n
			spent[lane] = gone + n * each
	return out


func empty() -> bool:
	return slots.is_empty()


## Whether `o` takes the very same out of the very same slots: what was shown is what is sold.
func same(o: Sweep) -> bool:
	return o != null and slots == o.slots and counts == o.counts and money == o.money and lanes == o.lanes
