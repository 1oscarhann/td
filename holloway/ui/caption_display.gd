class_name CaptionDisplay
extends CanvasLayer
## The on-screen half of the caption system. CaptionManager decides what to
## show and when; this only draws it. Restyle freely in caption_display.tscn
## (swap in a pixel font via the Text node's theme overrides).

const FADE_TIME := 0.25

@onready var _text: RichTextLabel = %Text

var _tween: Tween


func _ready() -> void:
	_text.text = ""
	_text.modulate.a = 0.0


func show_line(speaker_name: String, line: String, color: Color, color_whole_line: bool) -> void:
	var hex := color.to_html(false)
	var name_part := "[b]%s:[/b]" % _escape(speaker_name)
	var line_part := _escape(line)
	if color_whole_line:
		_text.text = "[center][color=#%s]%s %s[/color][/center]" % [hex, name_part, line_part]
	else:
		_text.text = "[center][color=#%s]%s[/color] %s[/center]" % [hex, name_part, line_part]
	_fade_to(1.0)


## Shows a line at full strength instantly, holds it, then fades it fast.
func flash_line(speaker_name: String, line: String, color: Color, color_whole_line: bool, duration: float) -> void:
	show_line(speaker_name, line, color, color_whole_line)
	if _tween:
		_tween.kill()
	_text.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_interval(duration)
	_tween.tween_property(_text, "modulate:a", 0.0, 0.3)


## Fades the current line out. Waits on a timer rather than the tween, so a
## killed tween can never leave the caller stuck.
func hide_line() -> void:
	_fade_to(0.0)
	await get_tree().create_timer(FADE_TIME, false).timeout


func hide_now() -> void:
	if _tween:
		_tween.kill()
	_text.modulate.a = 0.0
	_text.text = ""


func _fade_to(alpha: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_text, "modulate:a", alpha, FADE_TIME)


## Stops dialogue text from being read as BBCode ("[" becomes a literal bracket).
static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")
