class_name RoomAddress
extends RefCounted
## 2-4 (game-concept §14 "함께"; over Tailscale as now): the addresses of the start menu's 방 열기 and 들어가기.
##   parse      what a person typed or pasted -> the --join flag's address and port (CliOptions reads it: one parser), or why not in Korean
##   rank       this machine's addresses a friend can use: Tailscale (100.64.0.0/10) first, then the home network's private ones. Left out:
##              IPv6, loopback, 169.254 (no network), virtual adapters (WSL, Hyper-V ...) and public addresses (play is over Tailscale, and a
##              home's public address is not for showing on a screen)

## PROVISIONAL: how many addresses the menus show.
const SHOWN_MAX: int = 3
const TAILSCALE: String = "떨어져 있는 친구 (Tailscale)"
const LAN: String = "한집의 친구 (같은 공유기)"
## Parts of adapter names (lower case) whose addresses only this machine reaches.
const VIRTUAL: PackedStringArray = ["vethernet", "wsl", "hyper-v", "virtualbox", "vmware", "docker", "virbr", "veth", "br-"]


## What was typed, read: `error` "" = good; `text` is how it is shown and remembered (the port only when it is not the default).
class Parsed:
	extends RefCounted
	var address: String = ""
	var port: int = Config.DEFAULT_PORT
	var text: String = ""
	var error: String = ""

	func ok() -> bool:
		return error.is_empty()


static func parse(raw: String) -> Parsed:
	var p: Parsed = Parsed.new()
	var typed: String = ""
	for i: int in raw.length():
		var code: int = raw.unicode_at(i)
		if code > 0x20 and code != 0x7f and code != 0xa0 and code != 0x200b and code != 0xfeff:
			typed += raw[i]  # an address has no spaces: what a paste brought along goes
	if typed.is_empty():
		p.error = "주소를 넣으세요"
		return p
	if RegEx.create_from_string("^[A-Za-z0-9._:%\\[\\]-]+$").search(typed) == null:
		p.error = "주소는 숫자(예: 100.64.0.7)나 영문 컴퓨터 이름입니다"
		return p
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--join=" + typed]))
	if o.join_address.is_empty():
		p.error = "주소를 다시 확인하세요"
		return p
	if not o.errors.is_empty():
		p.error = "포트는 1~65535 사이 숫자입니다"
		return p
	if RegEx.create_from_string("^[0-9.]+$").search(o.join_address) != null and not o.join_address.is_valid_ip_address():
		p.error = "주소는 점으로 나눈 숫자 넷입니다 (예: 100.64.0.7)"
		return p
	p.address = o.join_address
	p.port = o.port
	p.text = text_of(p.address, p.port)
	return p


## The text a friend pastes into 들어가기 (and --join reads).
static func text_of(address: String, port: int) -> String:
	if port == Config.DEFAULT_PORT:
		return address
	return "%s:%d" % ["[%s]" % address if address.contains(":") else address, port]


## [address, TAILSCALE or LAN] of this machine, best first.
static func local_rows() -> Array[Array]:
	return rank(IP.get_local_interfaces())


## local_rows from IP.get_local_interfaces()' rows ({friendly, addresses}).
static func rank(interfaces: Array[Dictionary]) -> Array[Array]:
	var tail: Array[Array] = []
	var lan: Array[Array] = []
	for d: Dictionary in interfaces:
		var adapter: String = str(d.get("friendly", "")).to_lower()
		var is_virtual: bool = false
		for part: String in VIRTUAL:
			is_virtual = is_virtual or adapter.contains(part)
		var addresses: Array = d.get("addresses", [])
		for a: Variant in addresses:
			var address: String = str(a)
			if is_tailscale(address):
				tail.append([address, TAILSCALE])
			elif not is_virtual and is_private(address):
				lan.append([address, LAN])
	tail.append_array(lan)
	return tail.slice(0, SHOWN_MAX)


## The four numbers of an IPv4 address (none for anything else).
static func _numbers(address: String) -> PackedInt32Array:
	var out: PackedInt32Array = []
	if address.contains(":") or not address.is_valid_ip_address():
		return out
	for part: String in address.split("."):
		out.append(part.to_int())
	return out


static func is_tailscale(address: String) -> bool:
	var n: PackedInt32Array = _numbers(address)
	return n.size() == 4 and n[0] == 100 and n[1] >= 64 and n[1] <= 127


static func is_private(address: String) -> bool:
	var n: PackedInt32Array = _numbers(address)
	return n.size() == 4 and (n[0] == 10 or (n[0] == 172 and n[1] >= 16 and n[1] <= 31) or (n[0] == 192 and n[1] == 168))
