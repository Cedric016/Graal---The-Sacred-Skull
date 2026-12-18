extends Interactif
## Stèle d'un minijeu : il suffit que Mark la touche pour qu'elle s'active
## (la touche E marche aussi). Le lieu explique alors les règles et lance le défi.


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(corps: Node2D) -> void:
	if corps.is_in_group("joueur") and not Dialogue.actif and not Transition.occupe:
		interagir()
