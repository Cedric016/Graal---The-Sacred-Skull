class_name Joueur
extends CharacterBody2D
## Personnage contrôlé par le joueur (vue de dessus).
## Déplacement : flèches ou ZQSD. Interaction : E, Espace ou Entrée.
## Habillage : AnimatedSprite2D « Sprite » (animations idle_* et walk_*,
## dans les directions front, back, left, right).

@export var vitesse := 240.0

## Dernière direction regardée : front, back, left ou right.
var direction := "front"


func _ready() -> void:
	add_to_group("joueur")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var zone: Area2D = $ZoneInteraction
	zone.area_entered.connect(_on_zone_area_entered)
	zone.area_exited.connect(_on_zone_area_exited)


func _physics_process(_delta: float) -> void:
	if Dialogue.actif or Transition.occupe:
		velocity = Vector2.ZERO
	else:
		velocity = Input.get_vector("gauche", "droite", "haut", "bas") * vitesse
	move_and_slide()
	_animer()


func _animer() -> void:
	var sprite: AnimatedSprite2D = $Sprite
	if velocity.length() < 1.0:
		sprite.play("idle_" + direction)
		return
	if absf(velocity.x) > absf(velocity.y):
		direction = "right" if velocity.x > 0 else "left"
	else:
		direction = "front" if velocity.y > 0 else "back"
	sprite.play("walk_" + direction)


func _unhandled_input(event: InputEvent) -> void:
	if Dialogue.actif or Transition.occupe:
		return
	if event.is_action_pressed("interagir"):
		var zone: Area2D = $ZoneInteraction
		for cible in zone.get_overlapping_areas():
			if cible.has_method("interagir"):
				get_viewport().set_input_as_handled()
				cible.interagir()
				return


func _on_zone_area_entered(cible: Area2D) -> void:
	if cible.has_method("set_proche"):
		cible.set_proche(true)


func _on_zone_area_exited(cible: Area2D) -> void:
	if cible.has_method("set_proche"):
		cible.set_proche(false)

