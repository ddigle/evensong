class_name StrawWord
extends RefCounted
## What the farmer says to who tries a weapon on his scarecrow (Straw: a number stands over it) while he is outside and near (docs/design/life-first.md, ○):
## the first time in a day that he goes on, and once a day, after another weapon of the same kind was tried before it, which of the two he would take. Swords
## by swords and bows by bows only: a smaller number may come faster or from farther. And only where the weapons themselves differ that way: a number that is
## smaller because a prayer's zeal is over, or the weapon broke, is no reason to take the other.
## He says it at the blow, or at a later one if he cannot (somebody speaks, he dances, runs from the rain or is indoors). This machine's picture only: nothing
## saved, nothing sent.

enum Word { NONE, FIRST, BETTER, WORSE }

## PROVISIONAL (○ the lead): from how near he sees it (px between the feet of the two): in his fields he is some five tiles off by day.
const SEES_PX: float = 8.0 * Config.TILE

var _day: int = -2  # which day the rest is of (-1 is one too: the clock stands still)
var _said: Dictionary[int, bool] = {}
var _item: StringName = &""
var _amount: int = 0
var _found: Word = Word.NONE  # how the weapon in use did beside the one before it


## He struck it on day `day` with `item`, and it said `amount`: what there is to say of it now. Said or not: `tells`.
func struck(day: int, item: StringName, amount: int) -> Word:
	if day != _day:
		_day = day
		_said.clear()
		_item = &""
	if item != _item:
		_found = _beside(item, amount) if not _item.is_empty() else Word.NONE
	_item = item
	_amount = amount
	if not _said.has(Word.FIRST):
		return Word.FIRST
	return _found if not _said.has(Word.BETTER) else Word.NONE


## He has said `word`: of the last two one a day.
func tells(word: Word) -> void:
	_said[Word.FIRST if word == Word.FIRST else Word.BETTER] = true


func _beside(item: StringName, amount: int) -> Word:
	if Gear.base(item) != Gear.base(_item) or amount == _amount:
		return Word.NONE
	var up: int = signi(amount - _amount)
	if up != signi(_own(item) - _own(_item)):
		return Word.NONE
	return Word.BETTER if up > 0 else Word.WORSE


## How hard weapon `item` hits whole, of its kind (%).
static func _own(item: StringName) -> int:
	return Config.GEAR_DAMAGE_PCT.get(Gear.like(item), 100)
