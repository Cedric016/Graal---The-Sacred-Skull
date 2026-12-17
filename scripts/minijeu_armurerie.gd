extends Minijeu

@export var vitesse_joueur: float = 340.0
@export var pieces_objectif: int = 10
@export var vies_depart: int = 3
@export var vitesse_projectile_min: float = 210.0
@export var vitesse_projectile_max: float = 340.0
@export var intervalle_projectile: float = 0.85
@export var taille_ecran := Vector2(1280, 720)

var pieces_collectees: int = 0
var vies: int = 0
var actif: bool = true
var invulnerable_timer: float = 0.0

var racine_jeu: Node2D
var joueur: ColorRect
var label_consigne: Label
var label_pieces: Label
var label_vies: Label
var rect_flash: ColorRect
var timer_projectiles: Timer
var pieces_actives: Array[Control] = []
var projectiles_actifs: Array[Dictionary] = []

func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "armurerie"
	pieces_collectees = 0
	vies = vies_depart
	actif = true
	_creer_scene_jeu()
	_creer_pieces(pieces_objectif)
	timer_projectiles = Timer.new()
	timer_projectiles.wait_time = intervalle_projectile
	timer_projectiles.timeout.connect(_spawn_projectile)
	add_child(timer_projectiles)
	timer_projectiles.start()
	_spawn_projectile()

func _creer_scene_jeu() -> void:
	racine_jeu = Node2D.new()
	add_child(racine_jeu)

	var fond := ColorRect.new()
	fond.size = taille_ecran
	fond.color = Color(0.15, 0.13, 0.16, 1.0)
	racine_jeu.add_child(fond)

	label_consigne = Label.new()
	label_consigne.text = "Armurerie : esquivez les projectiles qui montent et collectez 10 pièces !"
	label_consigne.position = Vector2(24, 16)
	racine_jeu.add_child(label_consigne)

	label_pieces = Label.new()
	label_pieces.position = Vector2(24, 46)
	racine_jeu.add_child(label_pieces)

	label_vies = Label.new()
	label_vies.position = Vector2(24, 76)
	racine_jeu.add_child(label_vies)

	joueur = ColorRect.new()
	joueur.size = Vector2(44, 44)
	joueur.color = Color(0.3, 0.75, 0.95, 1.0)
	joueur.position = Vector2(taille_ecran.x * 0.5 - 22.0, 220.0)
	racine_jeu.add_child(joueur)

	rect_flash = ColorRect.new()
	rect_flash.size = taille_ecran
	rect_flash.color = Color(1, 1, 1, 0)
	rect_flash.z_index = 50
	racine_jeu.add_child(rect_flash)

	_mettre_a_jour_hud()

func _creer_pieces(quantite: int) -> void:
	for p in pieces_actives:
		if is_instance_valid(p):
			p.queue_free()
	pieces_actives.clear()

	for i in range(quantite):
		var piece := ColorRect.new()
		piece.size = Vector2(24, 24)
		piece.color = Color(0.95, 0.78, 0.15, 1.0)
		var x := randf_range(90.0, taille_ecran.x - 114.0)
		var y := randf_range(120.0, taille_ecran.y - 140.0)
		piece.position = Vector2(x, y)
		racine_jeu.add_child(piece)
		pieces_actives.append(piece)

func _spawn_projectile() -> void:
	if not actif:
		return
	var proj := ColorRect.new()
	proj.size = Vector2(18, 36)
	proj.color = Color(0.92, 0.28, 0.22, 1.0)
	var x := randf_range(60.0, taille_ecran.x - 78.0)
	proj.position = Vector2(x, taille_ecran.y + 10.0)
	racine_jeu.add_child(proj)

	var vitesse := randf_range(vitesse_projectile_min, vitesse_projectile_max)
	projectiles_actifs.append({"noeud": proj, "vitesse": vitesse})

func _process(delta: float) -> void:
	if not actif:
		return

	if invulnerable_timer > 0.0:
		invulnerable_timer = max(0.0, invulnerable_timer - delta)
		joueur.modulate.a = 0.45 if int(invulnerable_timer * 16.0) % 2 == 0 else 1.0
	else:
		joueur.modulate.a = 1.0

	_deplacer_joueur(delta)
	_mettre_a_jour_projectiles(delta)
	_verifier_pieces()

func _deplacer_joueur(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_action_pressed("gauche"):
		dir.x -= 1.0
	if Input.is_action_pressed("droite"):
		dir.x += 1.0
	if Input.is_action_pressed("haut"):
		dir.y -= 1.0
	if Input.is_action_pressed("bas"):
		dir.y += 1.0

	if dir != Vector2.ZERO:
		dir = dir.normalized()
		joueur.position += dir * vitesse_joueur * delta
		joueur.position.x = clamp(joueur.position.x, 16.0, taille_ecran.x - joueur.size.x - 16.0)
		joueur.position.y = clamp(joueur.position.y, 100.0, taille_ecran.y - joueur.size.y - 16.0)

func _mettre_a_jour_projectiles(delta: float) -> void:
	var rect_joueur := Rect2(joueur.position, joueur.size)
	for i in range(projectiles_actifs.size() - 1, -1, -1):
		var item: Dictionary = projectiles_actifs[i]
		var proj: ColorRect = item["noeud"]
		if not is_instance_valid(proj):
			projectiles_actifs.remove_at(i)
			continue

		proj.position.y -= float(item["vitesse"]) * delta
		var rect_proj := Rect2(proj.position, proj.size)

		if invulnerable_timer <= 0.0 and rect_joueur.intersects(rect_proj):
			proj.queue_free()
			projectiles_actifs.remove_at(i)
			_subir_degat()
			if not actif:
				return
			continue

		if proj.position.y + proj.size.y < -20.0:
			proj.queue_free()
			projectiles_actifs.remove_at(i)

func _verifier_pieces() -> void:
	var rect_joueur := Rect2(joueur.position, joueur.size)
	for i in range(pieces_actives.size() - 1, -1, -1):
		var piece: Control = pieces_actives[i]
		if not is_instance_valid(piece):
			pieces_actives.remove_at(i)
			continue
		var rect_piece := Rect2(piece.position, piece.size)
		if rect_joueur.intersects(rect_piece):
			piece.queue_free()
			pieces_actives.remove_at(i)
			pieces_collectees += 1
			_animer_piece()
			_jouer_son("res://assets/audio/key_pickup.wav")
			_mettre_a_jour_hud()
			if pieces_collectees >= pieces_objectif:
				_finir(true)
				return

func _subir_degat() -> void:
	vies -= 1
	invulnerable_timer = 0.8
	_mettre_a_jour_hud()
	_jouer_son("res://assets/audio/player_hurt.wav")

	rect_flash.color = Color(0.9, 0.2, 0.2, 0.45)
	var t_flash := create_tween()
	t_flash.tween_property(rect_flash, "color:a", 0.0, 0.25)

	var pos_base := position
	var t_sec := create_tween()
	t_sec.tween_property(self, "position", pos_base + Vector2(-8, 5), 0.04)
	t_sec.tween_property(self, "position", pos_base + Vector2(8, -5), 0.04)
	t_sec.tween_property(self, "position", pos_base, 0.04)

	if vies <= 0:
		_finir(false)

func _animer_piece() -> void:
	var t := create_tween()
	t.tween_property(label_pieces, "scale", Vector2(1.16, 1.16), 0.08)
	t.tween_property(label_pieces, "scale", Vector2(1.0, 1.0), 0.1)

func _finir(reussi: bool) -> void:
	if not actif:
		return
	actif = false
	if timer_projectiles != null:
		timer_projectiles.stop()

	if reussi:
		_jouer_son("res://assets/audio/ui_victory.wav")
		rect_flash.color = Color(0.35, 0.8, 0.25, 0.35)
		var t_ok := create_tween()
		t_ok.tween_property(rect_flash, "color:a", 0.0, 0.35)
	else:
		_jouer_son("res://assets/audio/ui_game_over.wav")
		rect_flash.color = Color(1.0, 0.4, 0.1, 0.6)
		var t_ko := create_tween()
		t_ko.tween_property(rect_flash, "color:a", 0.0, 0.4)

	var score: int = pieces_collectees * 50 + int(max(0, vies)) * 100
	terminer(reussi, score)

func _mettre_a_jour_hud() -> void:
	label_pieces.text = "Pièces : " + str(pieces_collectees) + " / " + str(pieces_objectif)
	label_vies.text = "Vies : " + str(max(0, vies))

func _jouer_son(chemin: String) -> void:
	if not ResourceLoader.exists(chemin):
		return
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = load(chemin)
	add_child(lecteur)
	lecteur.play()
	lecteur.finished.connect(lecteur.queue_free)
