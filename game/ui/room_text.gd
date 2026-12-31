class_name RoomText
extends RefCounted
## 2-4: what the start menu says when a session started from it did not start or ended (Korean, with what to do), from what the session
## knows (the refusal's name and what it carries, the exit code, how far the join got), never the English log line. (2-4c: a session has all a
## world played alone has, so nothing is missing in a room any more.)

const SAME_BUILD: String = "모두 게임 버전이 같아야 합니다. 같은 게임 파일을 받아 다시 켜세요."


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
	if reason == SessionClient.BAD_WELCOME:
		return "방과 말이 통하지 않습니다. " + SAME_BUILD  # format-29: a welcome this build does not read (another dungeon generator's too), before the chunks' count: they came whole
	if s.client != null and s.client.receiver.chunks > 0:
		return "월드를 다 받지 못했습니다. 회선이 느린지 보고 다시 들어가세요."
	return "답이 없습니다. 주소가 맞는지, 방이 열려 있는지, 방을 연 컴퓨터의 방화벽이 게임(UDP %d)을 허용하는지 확인하세요." % s.options.port


## The host's refusal `name` (NetProtocol.REFUSAL_NAMES) of a character of `class_id`; `taken`: the classes in the room (class_taken).
static func refused(name: String, taken: PackedStringArray, class_id: String) -> String:
	match name:
		"full":
			return "방이 가득 찼습니다. 한 사람이 나간 뒤 다시 들어가세요."
		"version":
			return "게임 버전이 서로 다릅니다. " + SAME_BUILD
		"class_taken":
			var free: PackedStringArray = []
			for c: String in Config.CLASSES:
				if not taken.has(c):
					free.append(NamesKo.class_name_of(c))
			if free.is_empty():
				return "방에 빈 직업이 없습니다. 한 사람이 나가면 그 직업의 캐릭터로 들어갈 수 있습니다."
			return "이미 방에 있는 직업입니다: %s. 다른 캐릭터로 들어가세요. 빈 직업: %s" % [NamesKo.class_name_of(class_id),
				", ".join(free)]
		"character":
			return "방이 이 캐릭터를 읽지 못했습니다. 모두 게임 버전이 같은지 확인하거나 다른 캐릭터로 들어가세요."
	return "방과 말이 통하지 않습니다. " + SAME_BUILD  # class, bad_hello, bad_refusal: only another build sends or hears them
