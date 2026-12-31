class_name TallFolk
extends TallView
## View only (● R124): one of the village, or the merchant, as the turned look shows him (VillagerView.be_tall, MerchantView.be_tall), out of art/tall/folk_<id>
## or art/tall/merchant.

## With his hand up, while he says something. Without it he stands.
const TALK: StringName = &"talk"

var _clock: float = 0.0
var _was: Vector2 = Vector2.INF


func _init(p_sheet: TallSheet) -> void:
	super()
	take(p_sheet)


## He is at `at` (px on the map) after `sec`, looks to `side` (Aim.Sector, in the picture), has jumped `up` (px) and `talks`.
func show_him(at: Vector2, sec: float, side: int, up: float = 0.0, talks: bool = false) -> void:
	var by: Vector2 = at - _was if _was != Vector2.INF else Vector2.ZERO
	_was = at
	_clock += sec * Config.NET_TICK_RATE
	gait.went(by, sec, by)
	var m: TallSheet.Move = sheet.moves[TALK if talks and gait.move == TallSheet.IDLE and sheet.moves.has(TALK) else sheet.shows(gait.move)]
	put(m, gait.frame(m, _clock), side, TallSheet.NONE, Vector2.ZERO, 0.0, up / DOT)
