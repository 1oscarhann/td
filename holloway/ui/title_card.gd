extends CanvasLayer
## Black chapter title card with white text: "CHAPTER ONE" / "JAMIE".
## Opaque from the first frame; play() fades the text in and out, then fades
## the black away to reveal the world.

const NUMBER_WORDS := ["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]

@export var text_fade_in := 1.4
@export var hold_time := 2.4
@export var text_fade_out := 1.0
@export var reveal_time := 1.6

@onready var _black: ColorRect = %Black
@onready var _text: Control = %TextBox
@onready var _number: Label = %Number
@onready var _title: Label = %Title


func _ready() -> void:
	_black.modulate.a = 1.0
	_text.modulate.a = 0.0


func play(number: int, title: String) -> void:
	var word: String = NUMBER_WORDS[number] if number >= 0 and number < NUMBER_WORDS.size() else str(number)
	_number.text = "CHAPTER " + word
	_title.text = title
	var tween := create_tween()
	tween.tween_interval(0.5)
	tween.tween_property(_text, "modulate:a", 1.0, text_fade_in)
	tween.tween_interval(hold_time)
	tween.tween_property(_text, "modulate:a", 0.0, text_fade_out)
	tween.tween_interval(0.4)
	tween.tween_property(_black, "modulate:a", 0.0, reveal_time)
	await tween.finished
