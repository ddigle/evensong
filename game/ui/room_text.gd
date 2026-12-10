class_name RoomText
extends RefCounted
## 2-4: what the start menu says when a session started from it did not start or ended (Korean, with what to do), from what the session
## knows (the refusal's name and what it carries, the exit code, how far the join got), never the English log line. Also what a session
## does not have yet (MISSING).

## What a solo world has and a session does not until the rest of stage 2-4 is in. The host writes the second dungeon's map, the saint, the
## spread and the hour back as they were (SessionHost.live_world), but not the living heretics: other kinds and elites become knives
## (WorldSave.apply_arena) and the second dungeon's are gone (a session has no arena there), for good. So the line says that too.
## The 방 열기 screen shows it for a world played alone. Empty it ("") when sessions have them all.
const MISSING: String = "같이 할 때는 아직 둘째 던전, 이단 종류, 오염 확산, 낮밤이 없습니다. 지금 살아 있는 이단은 단검 이단이 되거나 사라집니다."

const SAME_BUILD: String = "모두 같은 빌드여야 합니다. 같은 게임 파일을 받아 다시 켜세요."


## Why the session `s` ended (`reason`, `code`: NetSession.ended); "" = nothing to say (left, cancelled).
static func ended(s: NetSession, reason: String, code: int) -> String:
	if code == NetSession.EXIT_OK:
		return ""
	if s.role == NetSession.Role.HOST:
		return "방을 열지 못했습니다. 포트 %d번을 이미 쓰고 있습니다. 이 컴퓨터에 열린 다른 방을 닫고 다시 여세요." % s.options.port
	if code == NetSession.EXIT_REFUSED:
		return refused(s.client.refused_reason, s.client.refused_taken, s.local_class())
	if code == NetSession.EXIT_WORLD_MISMATCH:
		return "받은 월드가 맞지 않습니다. " + SAME_BUILD
	if reason == "lost the host":
		return "방이 닫혔거나 연결이 끊겼습니다. 방을 연 친구에게 물어보고 다시 들어가세요."
	if s.client != null and s.client.receiver.chunks > 0:
		return "월드를 다 받지 못했습니다. 회선이 느린지 보고 다시 들어가세요."
	return "답이 없습니다. 주소가 맞는지, 방이 열려 있는지, 방을 연 컴퓨터의 방화벽이 게임(UDP %d)을 허용하는지 확인하세요." % s.options.port


## The host's refusal `name` (NetProtocol.REFUSAL_NAMES) of a character of `class_id`; `taken`: the classes in the room (class_taken).
static func refused(name: String, taken: PackedStringArray, class_id: String) -> String:
	match name:
		"full":
			return "방이 가득 찼습니다. 한 사람이 나간 뒤 다시 들어가세요."
		"version":
			return "게임 빌드가 서로 다릅니다. " + SAME_BUILD
		"class_taken":
			var free: PackedStringArray = []
			for c: String in Config.CLASSES:
				if not taken.has(c):
					free.append(NamesKo.class_name_of(c))
			return "이미 방에 있는 직업입니다: %s. 다른 캐릭터로 들어가세요. 빈 직업: %s" % [NamesKo.class_name_of(class_id),
				", ".join(free) if not free.is_empty() else "없음"]
		"character":
			return "방이 이 캐릭터를 읽지 못했습니다. 모두 같은 빌드인지 확인하거나 다른 캐릭터로 들어가세요."
	return "방과 말이 통하지 않습니다. " + SAME_BUILD  # class, bad_hello, bad_refusal: only another build sends or hears them


## MISSING when `w` was played alone (it holds the second dungeon or the spread), else "".
static func missing_in(w: WorldSave.Saved) -> String:
	if w == null or not w.ok() or not (w.maps.has(Config.MAP_DUNGEON2) or w.spread != null):
		return ""
	return MISSING
