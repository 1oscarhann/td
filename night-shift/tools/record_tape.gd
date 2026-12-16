extends SceneTree
## THE TAPE, recorded whole with its sound (Godot's movie maker): plays it in
## real time (fixed 30 fps) exactly as the camcorder does, then quits. For
## hearing a change without playing the game, and for checking the levels.
##   xvfb-run -a $GODOT --path . --write-movie out.avi --fixed-fps 30 \
##       --resolution 640x360 -s res://tools/record_tape.gd
## (ffmpeg -i out.avi -c:v libx264 -c:a aac out.mp4 to share it.)

var _v = null


func _initialize() -> void:
	# (the autoloads get their _ready first)
	await process_frame
	await process_frame
	_v = load("res://scenes/tape/tape_view.gd").new()
	_v.context = {"now": Time.get_unix_time_from_system()}
	_v.closed.connect(_on_closed)
	root.add_child(_v)
	_v.start()
	print("RECORDING %.1f s" % _v.world.length)


func _on_closed(seconds: float, completed: bool) -> void:
	print("RECORDED %.1f s (completed %s)" % [seconds, completed])
	await process_frame
	await process_frame
	quit(0)
