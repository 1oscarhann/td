class_name Controls
extends RefCounted
## The controls, read from the real InputMap (never a hardcoded list that can
## go out of date). Used by the pause menu's Controls panel, the NIGHT SHIFT
## CHECKLIST pinned by the till, and tools/write_controls.gd (CONTROLS.md).
## Each entry: [what, actions (their keys joined with " / "), note].

const ENTRIES := [
	["walk", ["move_left", "move_right"], ""],
	["run", ["run"], "loud"],
	["crouch", ["crouch"], "quiet, fits under low ceilings"],
	["torch", ["torch_toggle"], "on / off"],
	["point the torch", [], "the mouse"],
	["use, pull, pick up", ["interact"], "hold"],
	["hide", ["interact"], "at a hiding spot (again to come out)"],
	["hold your breath", ["run"], "while you're hidden, 4 s at most"],
	["doors, ladders, stairs up", ["move_up"], ""],
	["ladders, stairs down", ["move_down"], ""],
	["pause", ["pause"], "restart from checkpoint is in there"],
]

const NAMES := {
	"Left": "left arrow", "Right": "right arrow", "Up": "up arrow", "Down": "down arrow",
	"Ctrl": "ctrl", "Shift": "shift", "Escape": "esc", "Space": "space", "Enter": "enter",
}


## One input event, in words: "a", "shift", "left click".
static func event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		var s := OS.get_keycode_string(code)
		return str(NAMES.get(s, s.to_lower()))
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: return "left click"
			MOUSE_BUTTON_RIGHT: return "right click"
			MOUSE_BUTTON_MIDDLE: return "middle click"
		return "mouse button %d" % ev.button_index
	if ev is InputEventJoypadButton:
		return "pad button %d" % ev.button_index
	return ev.as_text().to_lower()


## The keys for some actions: "a / left arrow / d / right arrow".
static func keys_text(actions: Array) -> String:
	var out := PackedStringArray()
	for a in actions:
		if not InputMap.has_action(a):
			continue
		for ev in InputMap.action_get_events(a):
			var t := event_text(ev)
			if not out.has(t):
				out.append(t)
	return " / ".join(out)


## [[what, keys, note], ...]
static func rows() -> Array:
	var out := []
	for e in ENTRIES:
		var keys: String = keys_text(e[1]) if not (e[1] as Array).is_empty() else ""
		if keys == "" and (e[1] as Array).size() > 0:
			continue                          # (an action with nothing bound: left out)
		out.append([e[0], keys if keys != "" else e[2], e[2] if keys != "" else ""])
	return out


## "torch: left click" lines (the checklist, the pause panel).
static func lines(with_notes := true) -> PackedStringArray:
	var out := PackedStringArray()
	for r in rows():
		var line := "%s: %s" % [r[0], r[1]]
		if with_notes and r[2] != "":
			line += "  (%s)" % r[2]
		out.append(line)
	return out


## The same list as Markdown (CONTROLS.md, the itch.io page).
static func markdown() -> String:
	var md := "# it's warm down here: controls\n\n"
	md += "Generated from the game's input map (tools/write_controls.gd), so it matches the game.\n\n"
	md += "| | keys | |\n|---|---|---|\n"
	for r in rows():
		md += "| %s | %s | %s |\n" % [r[0], r[1], r[2]]
	md += "\nThe same list is pinned by the till at the start of the game (walk up to it and press %s to read it), and it's on the pause menu (%s -> Controls).\n" % [keys_text(["interact"]), keys_text(["pause"])]
	return md
