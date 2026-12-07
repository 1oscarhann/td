extends Control
## Title screen: New Game / Continue / Quit.

@onready var _new_game: Button = %NewGame
@onready var _continue: Button = %Continue
@onready var _quit: Button = %Quit


func _ready() -> void:
	_continue.disabled = not SaveManager.has_any_save()
	_new_game.pressed.connect(func() -> void: Game.new_game())
	_continue.pressed.connect(func() -> void: SaveManager.load_latest())
	_quit.pressed.connect(func() -> void: get_tree().quit())
	(_new_game if _continue.disabled else _continue).grab_focus()
