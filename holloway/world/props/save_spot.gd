extends Interactable
## A safe spot (placeholder: a candle). Interact to save to the manual slot.
## Refuses while a zombie is hunting you, so it can't be used as a panic button.


func _on_interact(_by: Node) -> void:
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie is Zombie and zombie.is_hunting():
			Game.notify("Not safe to rest. Something's close.")
			return
	if SaveManager.save_game(SaveManager.MANUAL):
		Game.notify("Progress saved")
	else:
		Game.notify("Couldn't save!")
