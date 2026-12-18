extends AnimatedSprite2D
## Piège à pics du donjon (animation : 0 rentrés, 1 qui dépassent, 2 sortis).
## Les pics « clignotent » (image 1) juste avant de sortir : il faut s'écarter.
## Si Mark est sur la dalle quand ils sont sortis, il perd un cœur.

## Demi-largeur de la dalle, en pixels écran.
@export var portee := 28.0


func _ready() -> void:
	# Chaque piège démarre à un moment différent : ils ne sortent pas tous ensemble.
	await get_tree().create_timer(randf_range(0.0, 2.5)).timeout
	play()


func _process(_delta: float) -> void:
	if frame != 2 or not is_playing():
		return
	for joueur in get_tree().get_nodes_in_group("joueur"):
		var d: Vector2 = (joueur as Node2D).global_position - global_position
		if absf(d.x) < portee and absf(d.y) < portee and joueur.has_method("blesser"):
			joueur.blesser()
