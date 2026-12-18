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

## Bruits de pas dans l'herbe. Chaque fichier contient deux pas : on en joue un par
## foulée, en alternance (début et fin de chacun, en secondes).
const SON_PAS_HERBE := "res://assets/audio/player/footsteps/grass_footstep_%d.wav"
const NB_PAS_HERBE := 4
const EXTRAITS_PAS := [Vector2(0.085, 0.31), Vector2(0.385, 0.62)]
const VOLUME_PAS := 6.0          # dB (les fichiers sont enregistrés très bas)
const INTERVALLE_PAS := 0.25     # deux pas par cycle de marche (4 images à 8 images/s)

## Vrai à l'extérieur du donjon : Mark fait des bruits de pas dans l'herbe (voir lieu.gd).
var pas_herbe := false
var _son_pas: AudioStreamPlayer
var _sons_herbe: Array[AudioStream] = []
var _prochain_pas := 0.0
var _extrait := 0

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
	_son_pas = AudioStreamPlayer.new()
	add_child(_son_pas)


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
	_bruits_de_pas(delta)


## Un pas à chaque foulée tant que Mark avance ; silence dès qu'il s'arrête.
func _bruits_de_pas(delta: float) -> void:
	# fin de l'extrait : ne pas déborder sur le pas suivant du fichier
	if _son_pas.playing and _son_pas.get_playback_position() >= EXTRAITS_PAS[_extrait].y:
		_son_pas.stop()
	if not pas_herbe or mort or velocity.length() < 1.0:
		_prochain_pas = 0.0
		return
	_prochain_pas -= delta
	if _prochain_pas > 0.0:
		return
	_prochain_pas += INTERVALLE_PAS
	if _sons_herbe.is_empty():
		for i in NB_PAS_HERBE:
			_sons_herbe.append(load(SON_PAS_HERBE % (i + 1)))
	_extrait = 1 - _extrait
	_son_pas.stream = _sons_herbe.pick_random()
	_son_pas.pitch_scale = randf_range(0.92, 1.08)
	_son_pas.volume_db = VOLUME_PAS + randf_range(-1.5, 1.0)
	_son_pas.play(EXTRAITS_PAS[_extrait].x)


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
