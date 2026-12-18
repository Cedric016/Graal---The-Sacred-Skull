extends Minijeu
## Minijeu du réservoir : pousse les caisses sur les bombes avant que la mèche ne brûle.
##
## Règles (type Sokoban) :
##   - Mark se déplace case par case (flèches ou ZQSD) ;
##   - il pousse une caisse s'il marche contre elle et que la case derrière est libre ;
##   - il ne peut ni tirer une caisse, ni en pousser deux à la fois ;
##   - quand chaque bombe est couverte par une caisse, le niveau est réussi.
## Touches : R = recommencer le niveau, Retour arrière (ou U) = annuler le dernier coup.
## Chaque niveau a sa mèche de 20 secondes. Si elle arrive au bout : BOUM, Mark perd
## un cœur et le niveau recommence avec une mèche neuve (à 0 cœur : game over).
## R remet les caisses en place mais ne rallume pas la mèche.
##
## Pour tester seul : ouvrir scenes/minijeux/minijeu_explosifs.tscn et lancer avec F6.

## Durée de la mèche pour chaque niveau (en secondes).
@export var duree_niveau := 20.0
## En dessous de ce temps, la mèche devient rouge et clignote.
@export var seuil_alerte := 6.0

## Légende : # mur · espace sol · $ caisse · . bombe · * caisse sur bombe · @ Mark · + Mark sur bombe
## Les 3 niveaux ont été vérifiés avec un solveur (12, 28 et 35 coups minimum).
const NIVEAUX := [
	[
		"########",
		"#      #",
		"# $  . #",
		"#  ##  #",
		"# .  $ #",
		"#   @  #",
		"########",
	],
	[
		"#########",
		"#   #   #",
		"# $   $ #",
		"#  .#.  #",
		"## # # ##",
		"#   $   #",
		"#  .@   #",
		"#########",
	],
	[
		"########",
		"#  .   #",
		"# $##$ #",
		"# . @ .#",
		"# $##$ #",
		"#   .  #",
		"########",
	],
]

const CASE := 64
const DUREE_PAS := 0.13
const DIRECTIONS := {
	"haut": Vector2i.UP, "bas": Vector2i.DOWN, "gauche": Vector2i.LEFT, "droite": Vector2i.RIGHT,
}
const NOM_ANIM := {
	Vector2i.UP: "back", Vector2i.DOWN: "front", Vector2i.LEFT: "left", Vector2i.RIGHT: "right",
}

const TUILES := "res://assets/images/cartes/tuiles.png"
const SOLS := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
const MURS := [Vector2i(1, 2), Vector2i(2, 2)]
const TEX_BOMBE := "res://assets/images/cartes/objets/bombe.png"
const TEX_CAISSE := "res://assets/images/sprites/decorations/crate_wood.png"
const FRAMES_MARK := "res://assets/images/sprites/player/joueur_frames.tres"

const SON_PAS := "res://assets/audio/player/footsteps/stone_footstep_%d.wav"
const SON_POUSSE := "res://assets/audio/environment/doors/stone_door.wav"
const SON_NIVEAU := "res://assets/audio/ui/ui_confirm.wav"
const SON_VICTOIRE := "res://assets/audio/ui/ui_victory.wav"
const SON_ECHEC := "res://assets/audio/ui/ui_game_over.wav"
const MUSIQUE := "res://assets/audio/music/music_minigame.ogg"
const SON_MORT := "res://assets/audio/player/status/player_death.wav"

var niveau := 0
var temps_restant := 0.0
var bonus_temps := 0     # secondes restantes cumulées sur les niveaux réussis (score)
var coups := 0
var coups_total := 0
var actif := false
var en_mouvement := false

var murs := {}           # Vector2i -> true
var bombes := {}         # Vector2i -> true
var caisses := {}        # Vector2i -> Sprite2D
var pos_mark := Vector2i.ZERO
var regard := Vector2i.DOWN
var historique := []     # [{mark, caisses: Array[Vector2i]}]

var plateau: Node2D
var couche_sol: Node2D
var couche_objets: Node2D
var mark: AnimatedSprite2D
var label_niveau: Label
var label_bombes: Label
var label_coups: Label
var label_annonce: Label
var meche_fond: ColorRect
var meche: ColorRect
var label_meche: Label
var etincelle: ColorRect
var flash: ColorRect


func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "explosifs"
	RenderingServer.set_default_clear_color(Color("1b1410"))
	_creer_hud()
	_charger_niveau(0)
	_lancer_musique()


# --- Construction ---------------------------------------------------------------

## nouvelle_meche : faux quand le joueur recommence le niveau (R) : le temps continue.
func _charger_niveau(index: int, nouvelle_meche := true) -> void:
	niveau = index
	if nouvelle_meche:
		temps_restant = duree_niveau
	coups = 0
	historique.clear()
	murs.clear()
	bombes.clear()
	caisses.clear()
	if plateau:
		plateau.queue_free()

	var lignes: Array = NIVEAUX[index]
	var largeur := 0
	for ligne in lignes:
		largeur = max(largeur, (ligne as String).length())
	var hauteur := lignes.size()

	plateau = Node2D.new()
	plateau.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plateau.position = Vector2(640 - largeur * CASE / 2.0, 395 - hauteur * CASE / 2.0)
	add_child(plateau)
	couche_sol = Node2D.new()
	plateau.add_child(couche_sol)
	couche_objets = Node2D.new()
	couche_objets.y_sort_enabled = true
	plateau.add_child(couche_objets)

	var depart_caisses: Array[Vector2i] = []
	for y in hauteur:
		var ligne: String = lignes[y]
		for x in ligne.length():
			var c := ligne[x]
			var p := Vector2i(x, y)
			if c == "#":
				murs[p] = true
			if c in ".*+":
				bombes[p] = true
			if c in "$*":
				depart_caisses.append(p)
			if c in "@+":
				pos_mark = p

	# Sol : seulement les cases accessibles (remplissage depuis Mark)
	var interieur := {}
	var a_voir: Array[Vector2i] = [pos_mark]
	while not a_voir.is_empty():
		var p: Vector2i = a_voir.pop_back()
		if interieur.has(p) or murs.has(p) or p.x < 0 or p.y < 0 or p.x >= largeur or p.y >= hauteur:
			continue
		interieur[p] = true
		for d in DIRECTIONS.values():
			a_voir.append(p + d)

	var atlas: Texture2D = load(TUILES)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 7 + index
	for p in interieur:
		_poser_tuile(atlas, SOLS[0 if hasard.randf() < 0.55 else hasard.randi_range(1, 3)], p)
	for p in murs:
		_poser_tuile(atlas, MURS[(p.x + p.y) % 2], p)
	# Ombre portée des murs sur le sol (en bas et à droite) : murs et sol se distinguent mieux
	for p in interieur:
		if murs.has(p + Vector2i.UP):
			_poser_ombre(Rect2(Vector2(p * CASE), Vector2(CASE, 14)))
		if murs.has(p + Vector2i.LEFT):
			_poser_ombre(Rect2(Vector2(p * CASE), Vector2(10, CASE)))
	for p in bombes:
		_poser_bombe(p)
	for p in depart_caisses:
		caisses[p] = _creer_caisse(p)

	mark = AnimatedSprite2D.new()
	mark.sprite_frames = load(FRAMES_MARK)
	mark.scale = Vector2(0.62, 0.62)
	mark.offset = Vector2(0, -56)          # les pieds de Mark sur l'origine
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	couche_objets.add_child(mark)
	mark.position = _pied(pos_mark)
	regard = Vector2i.DOWN
	mark.play("idle_front")

	_maj_couvertures(false)
	_maj_hud()
	actif = true
	en_mouvement = false


func _poser_tuile(atlas: Texture2D, coord: Vector2i, p: Vector2i) -> void:
	var tex := AtlasTexture.new()
	tex.atlas = atlas
	tex.region = Rect2(coord.x * 32, coord.y * 32, 32, 32)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.scale = Vector2(2, 2)
	s.position = Vector2(p * CASE)
	couche_sol.add_child(s)


func _poser_ombre(zone: Rect2) -> void:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0.32)
	r.position = zone.position
	r.size = zone.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche_sol.add_child(r)


func _poser_bombe(p: Vector2i) -> void:
	var frames := SpriteFrames.new()
	var tex: Texture2D = load(TEX_BOMBE)
	for i in 2:
		var t := AtlasTexture.new()
		t.atlas = tex
		t.region = Rect2(i * 32, 0, 32, 32)
		frames.add_frame("default", t)
	frames.set_animation_speed("default", 6.0)
	var b := AnimatedSprite2D.new()
	b.sprite_frames = frames
	b.scale = Vector2(1.6, 1.6)
	b.position = _centre(p)
	b.name = "Bombe_%d_%d" % [p.x, p.y]
	couche_sol.add_child(b)
	b.play()


func _creer_caisse(p: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(TEX_CAISSE)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.centered = false
	s.offset = Vector2(-38, -79)           # bas-centre de la caisse visible
	s.scale = Vector2(0.9, 0.9)
	s.position = _pied(p)
	couche_objets.add_child(s)
	return s


func _centre(p: Vector2i) -> Vector2:
	return Vector2(p * CASE) + Vector2(CASE, CASE) / 2.0


func _pied(p: Vector2i) -> Vector2:
	return _centre(p) + Vector2(0, 26)


# --- Jeu ------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var cle := event as InputEventKey
	if not actif or cle == null or not cle.pressed:
		return
	var touche: Key = cle.physical_keycode
	if touche == KEY_R and not cle.echo:
		_charger_niveau(niveau, false)
		return
	if touche == KEY_BACKSPACE or touche == KEY_U:
		_annuler()
		return
	for action in DIRECTIONS:
		if event.is_action(action):
			_essayer_deplacement(DIRECTIONS[action])
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	if not actif:
		return
	# Touche maintenue : Mark continue d'avancer
	if not en_mouvement:
		for action in DIRECTIONS:
			if Input.is_action_pressed(action):
				_essayer_deplacement(DIRECTIONS[action])
				break
	temps_restant -= delta
	_maj_meche()
	if temps_restant <= 0.0:
		_explosion()


func _essayer_deplacement(d: Vector2i) -> void:
	if en_mouvement or not actif:
		return
	regard = d
	var cible := pos_mark + d
	if murs.has(cible):
		mark.play("idle_" + NOM_ANIM[d])
		return
	var caisse: Sprite2D = caisses.get(cible)
	if caisse:
		var derriere := cible + d
		if murs.has(derriere) or caisses.has(derriere):
			mark.play("idle_" + NOM_ANIM[d])
			return
		_memoriser()
		caisses.erase(cible)
		caisses[derriere] = caisse
		var t := create_tween()
		t.tween_property(caisse, "position", _pied(derriere), DUREE_PAS)
		_jouer_son(SON_POUSSE, -14.0)
	else:
		_memoriser()
	pos_mark = cible
	coups += 1
	coups_total += 1
	en_mouvement = true
	mark.play("walk_" + NOM_ANIM[d])
	_jouer_son(SON_PAS % randi_range(1, 6), -10.0)
	var tm := create_tween()
	tm.tween_property(mark, "position", _pied(pos_mark), DUREE_PAS)
	await tm.finished
	en_mouvement = false
	if not actif:
		return
	_maj_couvertures(true)
	_maj_hud()
	if _niveau_resolu():
		_niveau_reussi()
	elif not _direction_tenue():
		mark.play("idle_" + NOM_ANIM[regard])


func _direction_tenue() -> bool:
	for action in DIRECTIONS:
		if Input.is_action_pressed(action):
			return true
	return false


func _memoriser() -> void:
	historique.append({"mark": pos_mark, "caisses": caisses.keys()})


func _annuler() -> void:
	if en_mouvement or historique.is_empty():
		return
	var etat: Dictionary = historique.pop_back()
	var sprites: Array = caisses.values()
	caisses.clear()
	var positions: Array = etat["caisses"]
	for i in positions.size():
		var s: Sprite2D = sprites[i]
		caisses[positions[i]] = s
		s.position = _pied(positions[i])
	pos_mark = etat["mark"]
	mark.position = _pied(pos_mark)
	coups = max(0, coups - 1)
	_maj_couvertures(false)
	_maj_hud()


func _maj_couvertures(animer: bool) -> void:
	for p in caisses:
		var s: Sprite2D = caisses[p]
		var couverte := bombes.has(p)
		var avant := s.modulate
		s.modulate = Color(0.72, 1.0, 0.72) if couverte else Color.WHITE
		if animer and couverte and avant == Color.WHITE:
			var t := create_tween()
			t.tween_property(s, "scale", Vector2(1.0, 1.0), 0.07)
			t.tween_property(s, "scale", Vector2(0.9, 0.9), 0.1)
	# Une bombe couverte cesse de crépiter
	for p in bombes:
		var b := couche_sol.get_node_or_null("Bombe_%d_%d" % [p.x, p.y]) as AnimatedSprite2D
		if b:
			b.visible = not caisses.has(p)


func _bombes_couvertes() -> int:
	var n := 0
	for p in bombes:
		if caisses.has(p):
			n += 1
	return n


func _niveau_resolu() -> bool:
	return _bombes_couvertes() == bombes.size()


func _niveau_reussi() -> void:
	actif = false
	mark.play("idle_front")
	_jouer_son(SON_NIVEAU)
	bonus_temps += int(maxf(0.0, temps_restant))
	if niveau + 1 < NIVEAUX.size():
		await _annoncer("Niveau réussi !", Color("9be37a"))
		_charger_niveau(niveau + 1)
	else:
		_finir(true)


# --- Fin de partie --------------------------------------------------------------

func _explosion() -> void:
	actif = false
	temps_restant = 0.0
	_maj_meche()
	GameState.perdre_vie()   # l'explosion coûte un cœur (à 0 : game over)
	_jouer_son(SON_ECHEC)
	flash.color = Color(1.0, 0.55, 0.15, 0.85)
	create_tween().tween_property(flash, "color:a", 0.0, 0.6)
	var base := plateau.position
	var t := create_tween()
	for decalage in [Vector2(-12, 7), Vector2(11, -8), Vector2(-7, -5), Vector2(6, 6), Vector2.ZERO]:
		t.tween_property(plateau, "position", base + decalage, 0.05)
	if GameState.vies <= 0:
		_jouer_son(SON_MORT)  # Mark meurt : son de mort
		AnimationMort.jouer(mark)   # il chancelle et s'effondre (animation_mort.gd)
		_finir(false)
		return
	# Il reste des cœurs : le niveau recommence avec une mèche neuve
	mark.self_modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(mark, "self_modulate", Color.WHITE, 0.5)
	await _annoncer("BOUM ! Tu perds un cœur…", Color("ff9a4a"))
	if GameState.fin_de_partie:
		return
	await _annoncer("Niveau %d : la mèche est rallumée" % (niveau + 1), Color("f3efe6"))
	_charger_niveau(niveau)


func _finir(reussi: bool) -> void:
	actif = false
	var score := bonus_temps * 10 + (niveau + (1 if reussi else 0)) * 100
	if reussi:
		GameState.ajouter_objet("cle_1")
		_jouer_son(SON_VICTOIRE)
		flash.color = Color(0.46, 0.72, 0.16, 0.4)
		create_tween().tween_property(flash, "color:a", 0.0, 0.5)
		await _annoncer("Toutes les bombes sont couvertes !", Color("9be37a"))
	else:
		await _annoncer("BOUM ! La mèche est arrivée au bout…", Color("ff9a4a"))
	terminer(reussi, score)


# --- Interface ------------------------------------------------------------------

func _creer_hud() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)

	var bandeau := ColorRect.new()
	bandeau.color = Color(0.05, 0.04, 0.04, 0.75)
	bandeau.position = Vector2.ZERO
	bandeau.size = Vector2(1280, 64)
	couche.add_child(bandeau)

	var titre := _label("Le réservoir : couvre les bombes avec les caisses !", Vector2(24, 8), 22)
	couche.add_child(titre)
	label_niveau = _label("", Vector2(24, 36), 17)
	couche.add_child(label_niveau)
	label_bombes = _label("", Vector2(200, 36), 17)
	couche.add_child(label_bombes)
	label_coups = _label("", Vector2(440, 36), 17)
	couche.add_child(label_coups)

	var coeurs := CoeursHud.new()
	coeurs.position = Vector2(1280 - 24 - GameState.VIES_MAX * 38, 16)
	couche.add_child(coeurs)

	couche.add_child(_label("Mèche", Vector2(700, 8), 17))
	label_meche = _label("", Vector2(1000, 8), 17)
	label_meche.size = Vector2(100, 24)
	label_meche.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	couche.add_child(label_meche)
	meche_fond = ColorRect.new()
	meche_fond.color = Color(0.2, 0.15, 0.12)
	meche_fond.position = Vector2(700, 36)
	meche_fond.size = Vector2(400, 10)
	couche.add_child(meche_fond)
	meche = ColorRect.new()
	meche.color = Color("c9a13b")
	meche.position = meche_fond.position
	meche.size = meche_fond.size
	couche.add_child(meche)
	etincelle = ColorRect.new()
	etincelle.color = Color(1.0, 0.85, 0.35)
	etincelle.size = Vector2(12, 12)
	couche.add_child(etincelle)

	var aide := _label("Flèches / ZQSD : bouger et pousser    R : recommencer le niveau    Retour arrière : annuler",
			Vector2(0, 684), 16)
	aide.size = Vector2(1280, 28)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.modulate = Color(1, 1, 1, 0.8)
	couche.add_child(aide)

	label_annonce = _label("", Vector2(0, 320), 44)
	label_annonce.size = Vector2(1280, 80)
	label_annonce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_annonce.visible = false
	couche.add_child(label_annonce)

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	couche.add_child(flash)
	_maj_meche()


func _label(texte: String, pos: Vector2, taille: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.position = pos
	# Cormorant Garamond (thème du projet) est plus petite à taille égale : +3
	l.add_theme_font_size_override("font_size", taille + 3)
	if taille >= 20:
		l.theme_type_variation = &"Titre"   # titres et annonces en MedievalSharp
	l.add_theme_color_override("font_color", Color("f3efe6"))
	l.add_theme_color_override("font_outline_color", Color("14161f"))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _maj_hud() -> void:
	label_niveau.text = "Niveau %d / %d" % [niveau + 1, NIVEAUX.size()]
	label_bombes.text = "Bombes couvertes : %d / %d" % [_bombes_couvertes(), bombes.size()]
	label_coups.text = "Coups : %d" % coups


func _maj_meche() -> void:
	var ratio := clampf(temps_restant / duree_niveau, 0.0, 1.0)
	meche.size.x = meche_fond.size.x * ratio
	etincelle.position = meche.position + Vector2(meche.size.x - 6, -1)
	var alerte := temps_restant <= seuil_alerte
	meche.color = Color("d9452f") if alerte else Color("c9a13b")
	label_meche.text = "%d s" % ceili(maxf(0.0, temps_restant))
	label_meche.add_theme_color_override("font_color", Color("ff7a5c") if alerte else Color("f3efe6"))
	# L'étincelle crépite (et clignote plus vite quand il reste peu de temps)
	var vitesse := 16.0 if alerte else 8.0
	etincelle.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 1000.0 * vitesse))
	etincelle.visible = ratio > 0.0


func _annoncer(texte: String, couleur: Color) -> void:
	label_annonce.text = texte
	label_annonce.add_theme_color_override("font_color", couleur)
	label_annonce.visible = true
	label_annonce.pivot_offset = label_annonce.size / 2.0
	label_annonce.scale = Vector2(0.6, 0.6)
	var t := create_tween()
	t.tween_property(label_annonce, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK)
	await get_tree().create_timer(1.2).timeout
	label_annonce.visible = false


func _lancer_musique() -> void:
	if not ResourceLoader.exists(MUSIQUE):
		return
	var flux: AudioStream = load(MUSIQUE)
	if flux is AudioStreamOggVorbis:
		(flux as AudioStreamOggVorbis).loop = true
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = flux
	lecteur.volume_db = -10.0
	add_child(lecteur)
	lecteur.play()


func _jouer_son(chemin: String, volume_db := 0.0) -> void:
	if not ResourceLoader.exists(chemin):
		return
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = load(chemin)
	lecteur.volume_db = volume_db
	add_child(lecteur)
	lecteur.play()
	lecteur.finished.connect(lecteur.queue_free)
