class_name DriverPick
extends RefCounted
## Windows on a Snapdragon must draw with D3D12: its Vulkan driver dies compiling 3D shaders (`UNREACHABLE executed!`, godotengine/godot#116722).
## The ARM64 build starts with it (project.godot's `driver.arm64`). An x64 build is emulated there and only learns the graphics card's name
## once Vulkan is open, so it starts itself once more with D3D12, before anything 3D is drawn (Cli). The other machines keep Vulkan.

## In the environment once it has started itself again, so that it never does twice (where D3D12 does not open the engine goes back to
## Vulkan). Set by hand it keeps Vulkan there.
const DONE_ENV: String = "EVENSONG_DRIVER_PICKED"

## It is about to quit and start again: the title must not begin.
static var leaving: bool = false


## Whether a game on `os` that draws with `driver` on the card `adapter` is to start again with D3D12.
static func wrong(os: String, driver: String, adapter: String, done: bool) -> bool:
	return not done and os == "Windows" and driver == "vulkan" and (adapter.containsn("adreno") or adapter.containsn("qualcomm"))


## The flags of the second start: the first one's scene and game flags (the engine keeps its own, such as --fullscreen, to itself).
static func args_again(args: PackedStringArray, user_args: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = args.duplicate()
	out.append_array(["--rendering-driver", "d3d12"])
	if not user_args.is_empty():
		out.append("--")
		out.append_array(user_args)
	return out


## Starts again with D3D12 where that is needed (true: this one quits). The engine starts the second one after this one has closed.
static func start_again(tree: SceneTree) -> bool:
	if DisplayServer.get_name() == "headless" or not wrong(OS.get_name(), RenderingServer.get_current_rendering_driver_name(),
			RenderingServer.get_video_adapter_name(), OS.has_environment(DONE_ENV)):
		return false
	leaving = true
	print("EVENSONG_DRIVER vulkan on %s: starting again with d3d12" % RenderingServer.get_video_adapter_name())
	RenderingServer.render_loop_enabled = false  # no frame of it is drawn with Vulkan
	OS.set_environment(DONE_ENV, "1")
	OS.set_restart_on_exit(true, args_again(OS.get_cmdline_args(), OS.get_cmdline_user_args()))
	tree.quit(0)
	return true
