class_name LampNight
extends RefCounted
## How a night ended in which lamps of the pilgrims' road were put out (Snuffer): what one of the villagers has a word for on the day after, whoever is met
## first (VillagerTalk.Visit.tells_of_night; docs/design/life.md, ○). Looked at while the surface is shown (Main.step_road) and settled as the day breaks, before
## the dawn lights them again (Morning). Not saved, as he is not: a night loaded in the middle of has none. In a session the host looks, whatever map anyone is
## on, and tells every machine how it ended (NetProtocol.Note.LAMPS_NIGHT): each player hears of it from whom he meets.

## All were lit again before the dawn; some were not; he was struck down, whatever still was dark.
enum End {NONE, RELIT, DARK, FELLED}

## This machine's player pressed F at one that was out.
var his: bool = false
var _went_out: bool = false
var _who: HereticSim = null


## A look by night: who puts them out, if he is on his way (Snuffer.him), and how many lamps are dark now.
func look(him: HereticSim, dark: int) -> void:
	_went_out = _went_out or dark > 0
	if him != null:
		_who = him


## The day breaks on surface `data`: how it ended (NONE: no lamp went out), and the next night begins anew.
func ends(data: WorldData) -> End:
	var dark: bool = not PilgrimRoad.relit(data).is_empty()
	var end: End = End.NONE
	if _went_out or dark:
		end = End.FELLED if _who != null and not _who.alive() else End.DARK if dark else End.RELIT
	_went_out = false
	_who = null
	return end
