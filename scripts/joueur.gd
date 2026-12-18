class_name Joueur
extends CharacterBody2D
## Personnage contrôlé par le joueur (vue de dessus).
## Déplacement : flèches ou ZQSD. Interaction : E, Espace ou Entrée.
## Habillage : AnimatedSprite2D « Sprite » (animations idle_* et walk_*,
## dans les directions front, back, left, right).

@export var vitesse := 240.0

## Dernière direction regardée : front, back, left ou right.
var direction := "front"
## Temps d'invulnérabilité restant après une blessure (en secondes).
var invulnerable := 0.0
## Vrai une fois le dernier cœur perdu : l'animation de mort remplace idle/walk.
var mort := false

const SON_BLESSURE := "res://assets/audio/player/status/player_hurt.wav"
const SON_MORT := "res://assets/audio/player/status/player_death.wav"
const TEX_CLE := "res://assets/images/sprites/relics/key_complete.png"

## Les clés que Mark porte flottent près de lui (jusqu'à ce qu'il les pose sur l'autel).
var _cles: Node2D
var _temps := 0.0


func _ready() -> void:
	add_to_group("joueur")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var zone: Area2D = $ZoneInteraction
	zone.area_entered.connect(_on_zone_area_entered)
	zone.area_exited.connect(_on_zone_area_exited)
	_cles = Node2D.new()
	_cles.position = Vector2(30, -78)
	add_child(_cles)
	GameState.objet_ajoute.connect(_maj_cles.unbind(1))
	GameState.drapeau_pose.connect(_maj_cles.unbind(1))
	_maj_cles()


func _maj_cles() -> void:
	for c in _cles.get_children():
		c.queue_free()
	var portees := GameState.cles_portees()
	for i in portees.size():
		var s := Sprite2D.new()
		s.texture = load(TEX_CLE)
		s.scale = Vector2(0.2, 0.2)
		s.position = Vector2(i * 14, i * -6)
		_cles.add_child(s)


func _process(delta: float) -> void:
	# les clés flottent doucement
	_temps += delta
	_cles.position.y = -78 + sin(_temps * 3.0) * 3.0


func _physics_process(delta: float) -> void:
	if invulnerable > 0.0:
		invulnerable = maxf(0.0, invulnerable - delta)
		$Sprite.modulate.a = 0.35 if int(invulnerable * 14.0) % 2 == 0 else 1.0
		if invulnerable == 0.0:
			$Sprite.modulate = Color.WHITE
	if Dialogue.actif or Transition.occupe or GameState.fin_de_partie:
		velocity = Vector2.ZERO
	else:
		velocity = Input.get_vector("gauche", "droite", "haut", "bas") * vitesse
	move_and_slide()
	_animer()


func _animer() -> void:
	var sprite: AnimatedSprite2D = $Sprite
	if mort:
		return
	if velocity.length() < 1.0:
		sprite.play("idle_" + direction)
		return
	if absf(velocity.x) > absf(velocity.y):
		direction = "right" if velocity.x > 0 else "left"
	else:
		direction = "front" if velocity.y > 0 else "back"
	sprite.play("walk_" + direction)


## Mark est touché (piège…) : il perd un cœur, clignote et rougit un instant.
func blesser() -> void:
	if invulnerable > 0.0 or Transition.occupe or GameState.fin_de_partie:
		return
	invulnerable = 1.2
	GameState.perdre_vie()
	var chemin_son := SON_MORT if GameState.vies <= 0 else SON_BLESSURE  # dernier cœur : son de mort
	if ResourceLoader.exists(chemin_son):
		var son := AudioStreamPlayer.new()
		son.stream = load(chemin_son)
		add_child(son)
		son.play()
		son.finished.connect(son.queue_free)
	if GameState.vies <= 0:
		_mourir()
		return
	var t := create_tween()
	$Sprite.self_modulate = Color(1, 0.35, 0.35)
	t.tween_property($Sprite, "self_modulate", Color.WHITE, 0.4)


## Dernier cœur perdu : Mark chancelle, s'effondre et reste allongé (voir animation_mort.gd).
func _mourir() -> void:
	mort = true
	velocity = Vector2.ZERO
	invulnerable = 0.0
	_cles.visible = false
	AnimationMort.jouer($Sprite)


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
