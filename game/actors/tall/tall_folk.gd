class_name TallFolk
extends TallView
## View only (● R124): one of the village, or the merchant, as the turned look shows him (VillagerView.be_tall, MerchantView.be_tall), out of art/tall/<face>
## (Villagers.face_of: "farmer_a"), or art/tall/<id> ("farmer", "merchant") where that is not.

## What he does where he stands: he says something, his hand up; is at his work; is on his knees before the altar. Without the one asked for he stands.
const TALK: StringName = &"talk"
const WORK: StringName = &"work"
const PRAY: StringName = &"pray"

var _clock: float = 0.0
var _was: Vector2 = Vector2.INF


func _init(p_sheet: TallSheet) -> void:
	super()
	gait.used = Config.VILLAGER_SPEED
	take(p_sheet)


static func sheet_for(face: StringName, id: StringName) -> TallSheet:
	var own: TallSheet = TallSheet.named(face) if not face.is_empty() else null
	return own if own != null else TallSheet.named(id)


## He is at `at` (px on the map) after `sec`, looks to `side` (Aim.Sector, in the picture), has jumped `up` (px) and `does` one of those (&"": none).
func show_him(at: Vector2, sec: float, side: int, up: float = 0.0, does: StringName = &"") -> void:
	var by: Vector2 = at - _was if _was != Vector2.INF else Vector2.ZERO
	_was = at
	_clock += sec * Config.NET_TICK_RATE
	gait.went(by, sec, by)
	var m: TallSheet.Move = sheet.moves[does if gait.move == TallSheet.IDLE and sheet.moves.has(does) else sheet.shows(gait.move)]
	put(m, gait.frame(m, _clock), side, TallSheet.NONE, Vector2.ZERO, 0.0, up / DOT)
