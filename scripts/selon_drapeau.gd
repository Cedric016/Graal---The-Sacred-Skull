extends Node2D
## Affiche ou cache ce nœud selon un drapeau de GameState.
## À poser sur un Sprite2D ou un AnimatedSprite2D du décor.
##
## Exemples dans le donjon :
##   - porte fermée : drapeau = "minijeu_explosifs_reussi", visible_si_pose = false
##   - porte ouverte : même drapeau, visible_si_pose = true

@export var drapeau := ""
## Vrai : visible quand le drapeau est posé. Faux : visible tant qu'il ne l'est pas.
@export var visible_si_pose := true


func _ready() -> void:
	_maj()
	GameState.drapeau_pose.connect(_on_drapeau_pose)


func _on_drapeau_pose(_nom: String) -> void:
	_maj()


func _maj() -> void:
	visible = GameState.a_drapeau(drapeau) == visible_si_pose
