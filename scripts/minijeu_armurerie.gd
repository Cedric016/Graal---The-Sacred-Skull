extends Minijeu
## Minijeu de l'armurerie : survivre 40 secondes aux salves de flèches.
##
## Règles :
##   - Mark se déplace librement (flèches ou ZQSD) dans l'armurerie ;
##   - avant chaque salve, des traits rouges montrent où les flèches vont passer ;
##   - chaque flèche reçue coûte un cœur (cœurs communs à toute l'aventure) ;
##   - tenir 40 secondes = défi réussi. À 0 cœur, l'aventure recommence.
##
## Difficulté progressive (jamais impossible) :
##   - les salves deviennent plus rapides, plus rapprochées, et moins annoncées ;
##   - une salve n'est annoncée qu'une fois la précédente passée (jamais deux à la fois) ;
##   - de nouveaux types de salves apparaissent (tirs visés, puis croisements) ;
##   - chaque salve garde un passage libre que Mark peut atteindre à temps.
##
## Pour tester seul : ouvrir scenes/minijeux/minijeu_armurerie.tscn et lancer avec F6.

@export var duree_secondes := 40.0
@export var vitesse_mark := 300.0

# --- Arène (pixels écran) ---------------------------------------------------------
const CASE := 64
const GAUCHE := 104.0       # bord intérieur des murs (là où naissent / se plantent les flèches)
const DROITE := 1176.0
const HAUT := 120.0
const BAS := 664.0
# Zone où peuvent aller les pieds de Mark
const PIEDS_MIN := Vector2(126, 150)
const PIEDS_MAX := Vector2(1154, 652)
const HAUTEUR_TORSE := 30.0  # le centre touché est au niveau du torse
const RAYON_TOUCHE := 15.0
const LONGUEUR_FLECHE := 46.0

# Couloirs des salves : 10 rangées, 19 colonnes (alignées sur le torse de Mark)
const RANGEES := 10
const ECART_RANGEE := 54.0
const Y_RANGEE0 := 138.0
const COLONNES := 19
const ECART_COLONNE := 56.0
const X_COLONNE0 := 140.0

const TUILES := "res://assets/images/cartes/tuiles.png"
const T_CHAPERON := Vector2i(1, 2)
const T_BRIQUES := [Vector2i(3, 2), Vector2i(4, 2)]
const T_MUR_G := Vector2i(5, 2)
const T_MUR_D := Vector2i(6, 2)
const T_MUR_B := Vector2i(7, 2)
const T_COIN_BG := Vector2i(0, 3)
const T_COIN_BD := Vector2i(1, 3)
const T_METAL := [Vector2i(1, 1), Vector2i(2, 1)]
const T_SOLS := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
const T_SOL_OMBRE := Vector2i(4, 0)

const TEX_FLECHE := "res://assets/images/sprites/armory/arrow.png"
const TEX_ARBALETE := "res://assets/images/sprites/armory/crossbow_turret.png"
const TEX_TORCHE := "res://assets/images/sprites/decorations/torch_lit.png"
const TEX_RATELIER := "res://assets/images/sprites/decorations/weapon_rack.png"
const TEX_BANNIERE := "res://assets/images/sprites/decorations/banner_royal.png"
const FRAMES_MARK := "res://assets/images/sprites/player/joueur_frames.tres"
const MUSIQUE := "res://assets/audio/music/music_minigame.ogg"
const SON_BLESSURE := "res://assets/audio/player/status/player_hurt.wav"
const SON_MORT := "res://assets/audio/player/status/player_death.wav"
const SON_VICTOIRE := "res://assets/audio/ui/ui_victory.wav"
const SON_PALIER := "res://assets/audio/ui/ui_confirm.wav"

var temps := 0.0               # temps écoulé
var actif := false
var invulnerable := 0.0
var prochaine_volee := 0.6     # pause avant la prochaine salve
var palier := 0
var regard := "front"

var volees: Array = []         # salves annoncées : {reste, tirs, marques, vitesse}
var tirs_differes: Array = []  # {delai, pos, dir, vitesse}
var fleches: Array = []        # {noeud, dir, vitesse}
var arbaletes := {}            # mur -> Array[Sprite2D]

var arene: Node2D
var couche_marques: Node2D
var couche_fleches: Node2D
var mark: AnimatedSprite2D
var barre: ColorRect
var barre_fond: ColorRect
var label_temps: Label
var label_annonce: Label
var flash: ColorRect
var son_sifflement: AudioStreamWAV
var son_impact: AudioStreamWAV
var _dernier_impact := 0.0


func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "armurerie"
	RenderingServer.set_default_clear_color(Color("101216"))
	randomize()
	son_sifflement = _generer_sifflement()
	son_impact = _generer_impact()
	_construire_arene()
	_creer_hud()
	_lancer_musique()
	await _annoncer("Tiens 40 secondes !", Color("f3efe6"))
	actif = true


# --- Construction de l'armurerie ------------------------------------------------------

func _construire_arene() -> void:
	arene = Node2D.new()
	add_child(arene)
	var sol := Node2D.new()
	sol.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arene.add_child(sol)
	var atlas: Texture2D = load(TUILES)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 40
	for r in 11:
		for c in range(1, 19):
			var t: Vector2i
			if r == 0:
				t = T_CHAPERON
			elif r == 1:
				t = T_CHAPERON if c in [1, 18] else T_BRIQUES[c % 2]
			elif r == 10:
				t = T_COIN_BG if c == 1 else (T_COIN_BD if c == 18 else T_MUR_B)
			elif c == 1:
				t = T_MUR_G
			elif c == 18:
				t = T_MUR_D
			elif r == 2:
				t = T_SOL_OMBRE
			elif c >= 4 and c <= 15 and r >= 3 and r <= 8:
				t = T_METAL[(c + r) % 2]
			else:
				t = T_SOLS[0 if hasard.randf() < 0.6 else hasard.randi_range(1, 3)]
			_tuile(sol, atlas, t, Vector2(c * CASE, r * CASE))

	# Flèches brisées qui jonchent le sol (souvenir des visiteurs précédents)
	var tex_fleche: Texture2D = load(TEX_FLECHE)
	for i in 14:
		var s := Sprite2D.new()
		s.texture = tex_fleche
		s.scale = Vector2(0.3, 0.3)
		s.rotation = hasard.randf_range(0, TAU)
		s.position = Vector2(hasard.randf_range(150, 1130), hasard.randf_range(170, 630))
		s.modulate = Color(0.75, 0.7, 0.65, 0.55)
		s.region_enabled = true
		s.region_rect = Rect2(0, hasard.randi_range(0, 40), 53, 70)
		arene.add_child(s)

	# Décor du mur du fond : bannière, torches, râteliers
	_deco(TEX_BANNIERE, Vector2(640, 60), 0.62, 1)
	for x in [300.0, 980.0]:
		_deco(TEX_RATELIER, Vector2(x, 124), 0.62, 1)
	var frames_torche := _frames_bande(TEX_TORCHE, 4, 8.0)
	for x in [176.0, 470.0, 810.0, 1104.0]:
		var t := AnimatedSprite2D.new()
		t.sprite_frames = frames_torche
		t.position = Vector2(x, 82)
		t.scale = Vector2(0.62, 0.62)
		arene.add_child(t)
		t.play()

	# Arbalètes sur les quatre murs
	var tex_arbalete: Texture2D = load(TEX_ARBALETE)
	var murs := {
		"haut": {"pos": [Vector2(240, 112), Vector2(400, 112), Vector2(560, 112), Vector2(720, 112), Vector2(880, 112), Vector2(1040, 112)], "rot": 0.0},
		"bas": {"pos": [Vector2(240, 680), Vector2(440, 680), Vector2(640, 680), Vector2(840, 680), Vector2(1040, 680)], "rot": PI},
		"gauche": {"pos": [Vector2(88, 220), Vector2(88, 390), Vector2(88, 560)], "rot": PI / 2},
		"droite": {"pos": [Vector2(1192, 220), Vector2(1192, 390), Vector2(1192, 560)], "rot": -PI / 2},
	}
	for mur in murs:
		arbaletes[mur] = []
		for p in murs[mur]["pos"]:
			var a := Sprite2D.new()
			a.texture = tex_arbalete
			a.scale = Vector2(0.42, 0.42)
			a.rotation = murs[mur]["rot"]
			a.position = p
			a.z_index = 3
			arene.add_child(a)
			arbaletes[mur].append(a)

	couche_marques = Node2D.new()
	arene.add_child(couche_marques)

	mark = AnimatedSprite2D.new()
	mark.sprite_frames = load(FRAMES_MARK)
	mark.scale = Vector2(0.8, 0.8)
	mark.offset = Vector2(0, -56)      # les pieds sur l'origine
	mark.position = Vector2(640, 520)
	mark.z_index = 2
	arene.add_child(mark)
	mark.play("idle_front")

	couche_fleches = Node2D.new()
	couche_fleches.z_index = 4
	arene.add_child(couche_fleches)

	# Vignette : les bords de la pièce restent dans la pénombre
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0))
	grad.set_color(1, Color(0, 0, 0, 0.62))
	grad.add_point(0.55, Color(0, 0, 0, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 256
	tex.height = 144
	var vignette := Sprite2D.new()
	vignette.texture = tex
	vignette.centered = false
	vignette.scale = Vector2(5, 5)
	vignette.z_index = 6
	arene.add_child(vignette)


func _tuile(parent: Node2D, atlas: Texture2D, coord: Vector2i, pos: Vector2) -> void:
	var t := AtlasTexture.new()
	t.atlas = atlas
	t.region = Rect2(coord.x * 32, coord.y * 32, 32, 32)
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.scale = Vector2(2, 2)
	s.position = pos
	parent.add_child(s)


func _deco(chemin: String, pos: Vector2, echelle: float, z: int) -> void:
	var s := Sprite2D.new()
	s.texture = load(chemin)
	s.position = pos
	s.scale = Vector2(echelle, echelle)
	s.z_index = z
	arene.add_child(s)


func _frames_bande(chemin: String, n: int, fps: float) -> SpriteFrames:
	var tex: Texture2D = load(chemin)
	var f := SpriteFrames.new()
	var w := tex.get_width() / n
	for i in n:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(i * w, 0, w, tex.get_height())
		f.add_frame("default", a)
	f.set_animation_speed("default", fps)
	return f


# --- Boucle de jeu ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_maj_marques(delta)
	_maj_fleches(delta)
	if not actif:
		return
	temps += delta
	_deplacer_mark(delta)
	_maj_hud()
	_paliers()

	# Nouvelle salve dès que la précédente est passée (jamais deux salves dangereuses
	# en même temps : c'est ce qui garde le jeu juste). Pas de salve dans les 2 dernières s.
	if volees.is_empty() and tirs_differes.is_empty() and fleches.is_empty():
		prochaine_volee -= delta
	if prochaine_volee <= 0.0 and temps < duree_secondes - 2.0:
		_preparer_volee()
		prochaine_volee = lerpf(0.5, 0.1, _avancement())

	# Salves annoncées qui se déclenchent
	for v in volees.duplicate():
		v["reste"] -= delta
		if v["reste"] <= 0.0:
			volees.erase(v)
			for m in v["marques"]:
				if is_instance_valid(m):
					m.queue_free()
			for tir in v["tirs"]:
				tirs_differes.append(tir)
			_recul_arbaletes(v["murs"])
			_jouer(son_sifflement, -9.0, randf_range(0.9, 1.15))
	for tir in tirs_differes.duplicate():
		tir["delai"] -= delta
		if tir["delai"] <= 0.0:
			tirs_differes.erase(tir)
			_tirer(tir["pos"], tir["dir"], tir["vitesse"])

	if temps >= duree_secondes:
		_victoire()


func _avancement() -> float:
	return clampf(temps / duree_secondes, 0.0, 1.0)


func _deplacer_mark(delta: float) -> void:
	var dir := Input.get_vector("gauche", "droite", "haut", "bas")
	var p := mark.position + dir * vitesse_mark * delta
	mark.position = p.clamp(PIEDS_MIN, PIEDS_MAX)
	if dir.length() > 0.1:
		if absf(dir.x) > absf(dir.y):
			regard = "right" if dir.x > 0 else "left"
		else:
			regard = "front" if dir.y > 0 else "back"
		mark.play("walk_" + regard)
	else:
		mark.play("idle_" + regard)
	if invulnerable > 0.0:
		invulnerable = maxf(0.0, invulnerable - delta)
		mark.modulate.a = 0.35 if int(invulnerable * 14.0) % 2 == 0 else 1.0
	else:
		mark.modulate.a = 1.0


func _torse() -> Vector2:
	return mark.position - Vector2(0, HAUTEUR_TORSE)


func _paliers() -> void:
	if palier == 0 and temps >= 12.0:
		palier = 1
		_jouer_fichier(SON_PALIER, -6.0)
		_annoncer("Les arbalètes accélèrent !", Color("f0b84a"))
	elif palier == 1 and temps >= 26.0:
		palier = 2
		_jouer_fichier(SON_PALIER, -6.0)
		_annoncer("Tirs croisés : tiens bon !", Color("ff7a4a"))


# --- Salves -------------------------------------------------------------------------------

func _preparer_volee() -> void:
	var d := _avancement()
	var annonce := lerpf(0.9, 0.55, d)
	var vitesse := lerpf(430.0, 640.0, d)
	var choix := randf()
	var volee := {"reste": annonce, "tirs": [], "marques": [], "murs": []}
	if palier == 0:
		if choix < 0.5:
			_salve_rangees(volee, randi() % 2 == 0, 3, vitesse)
		elif choix < 0.8:
			_salve_colonnes(volee, randi() % 2 == 0, 3, vitesse)
		else:
			_salve_visee(volee, 1, vitesse)
	elif palier == 1:
		if choix < 0.35:
			_salve_rangees(volee, randi() % 2 == 0, 2, vitesse)
		elif choix < 0.7:
			_salve_colonnes(volee, randi() % 2 == 0, 2, vitesse)
		else:
			_salve_visee(volee, 2, vitesse)
	else:
		if choix < 0.4:
			# Croisement : une rangée et une colonne en même temps.
			# La case à l'intersection des deux passages libres est toujours sûre.
			volee["reste"] += 0.2
			_salve_rangees(volee, randi() % 2 == 0, 2, vitesse)
			_salve_colonnes(volee, randi() % 2 == 0, 3, vitesse)
		elif choix < 0.6:
			_salve_rangees(volee, randi() % 2 == 0, 2, vitesse)
		elif choix < 0.8:
			_salve_colonnes(volee, randi() % 2 == 0, 2, vitesse)
		else:
			_salve_visee(volee, 3, vitesse)
	volees.append(volee)


## Choisit où laisser le passage libre : parmi ceux que Mark peut atteindre à temps.
func _choisir_trou(nb: int, taille: int, origine: float, pas: float, pos_mark: float,
		dist_tireur: float, annonce: float, vitesse: float) -> int:
	var temps_dispo := annonce + dist_tireur / vitesse
	var portee := vitesse_mark * temps_dispo * 0.7
	var possibles: Array[int] = []
	var meilleur := 0
	var meilleure_dist := INF
	for debut in range(0, nb - taille + 1):
		var centre := origine + pas * (debut + (taille - 1) / 2.0)
		var marge := pas * taille / 2.0 - RAYON_TOUCHE - 4.0
		var dist := maxf(0.0, absf(centre - pos_mark) - marge)
		if dist <= portee:
			possibles.append(debut)
		if dist < meilleure_dist:
			meilleure_dist = dist
			meilleur = debut
	return possibles.pick_random() if not possibles.is_empty() else meilleur


func _salve_rangees(volee: Dictionary, depuis_gauche: bool, trou: int, vitesse: float) -> void:
	var t := _torse()
	var x0 := GAUCHE - 8.0 if depuis_gauche else DROITE + 8.0
	var debut := _choisir_trou(RANGEES, trou, Y_RANGEE0, ECART_RANGEE, t.y, absf(t.x - x0),
			volee["reste"], vitesse)
	var dir := Vector2.RIGHT if depuis_gauche else Vector2.LEFT
	volee["trou_y"] = Y_RANGEE0 + ECART_RANGEE * (debut + (trou - 1) / 2.0)   # passage libre (torse)
	for k in RANGEES:
		if k >= debut and k < debut + trou:
			continue
		var y := Y_RANGEE0 + k * ECART_RANGEE
		volee["tirs"].append({"delai": randf_range(0.0, 0.12), "pos": Vector2(x0, y), "dir": dir, "vitesse": vitesse})
		volee["marques"].append(_marque_ligne(Vector2(GAUCHE, y), Vector2(DROITE, y)))
	volee["murs"].append("gauche" if depuis_gauche else "droite")


func _salve_colonnes(volee: Dictionary, depuis_haut: bool, trou: int, vitesse: float) -> void:
	var t := _torse()
	var y0 := HAUT - 8.0 if depuis_haut else BAS + 8.0
	var debut := _choisir_trou(COLONNES, trou, X_COLONNE0, ECART_COLONNE, t.x, absf(t.y - y0),
			volee["reste"], vitesse)
	var dir := Vector2.DOWN if depuis_haut else Vector2.UP
	volee["trou_x"] = X_COLONNE0 + ECART_COLONNE * (debut + (trou - 1) / 2.0)  # passage libre
	for k in COLONNES:
		if k >= debut and k < debut + trou:
			continue
		var x := X_COLONNE0 + k * ECART_COLONNE
		volee["tirs"].append({"delai": randf_range(0.0, 0.12), "pos": Vector2(x, y0), "dir": dir, "vitesse": vitesse})
		volee["marques"].append(_marque_ligne(Vector2(x, HAUT), Vector2(x, BAS)))
	volee["murs"].append("haut" if depuis_haut else "bas")


## Tirs visés : chaque arbalète vise l'endroit où se trouve Mark au moment de l'annonce.
func _salve_visee(volee: Dictionary, nombre: int, vitesse: float) -> void:
	var murs := ["haut", "bas", "gauche", "droite"]
	murs.shuffle()
	for i in nombre:
		var mur: String = murs[i % murs.size()]
		var a: Sprite2D = (arbaletes[mur] as Array).pick_random()
		var depart := a.position
		var cible := _torse()
		var dir := (cible - depart).normalized()
		volee["tirs"].append({"delai": i * 0.22, "pos": depart, "dir": dir, "vitesse": vitesse * 1.05})
		volee["marques"].append(_marque_ligne(depart, depart + dir * 1600.0, 3.0))
		volee["murs"].append(mur)
		volee["vise"] = cible


func _marque_ligne(a: Vector2, b: Vector2, epaisseur := 4.0) -> Line2D:
	var l := Line2D.new()
	l.points = PackedVector2Array([a, b])
	l.width = epaisseur
	l.default_color = Color(0.95, 0.18, 0.15, 0.0)
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	couche_marques.add_child(l)
	return l


## Les traits d'annonce clignotent de plus en plus vite à l'approche du tir.
func _maj_marques(_delta: float) -> void:
	for v in volees:
		var urgence := 1.0 - clampf(v["reste"] / 0.9, 0.0, 1.0)
		var a := 0.25 + 0.45 * absf(sin(Time.get_ticks_msec() / 1000.0 * lerpf(9.0, 26.0, urgence)))
		for m in v["marques"]:
			if is_instance_valid(m):
				(m as Line2D).default_color.a = a


func _recul_arbaletes(murs: Array) -> void:
	for mur in murs:
		for a in arbaletes[mur]:
			var s: Sprite2D = a
			var t := create_tween()
			s.modulate = Color(1.6, 1.2, 0.8)
			t.tween_property(s, "scale", Vector2(0.36, 0.36), 0.05)
			t.parallel().tween_property(s, "modulate", Color.WHITE, 0.25)
			t.tween_property(s, "scale", Vector2(0.42, 0.42), 0.15)


# --- Flèches --------------------------------------------------------------------------------

func _tirer(pos: Vector2, dir: Vector2, vitesse: float) -> void:
	var f := Node2D.new()
	f.position = pos
	f.rotation = dir.angle() - PI / 2.0      # l'image de la flèche pointe vers le bas
	var trainee := Line2D.new()
	trainee.points = PackedVector2Array([Vector2(0, -LONGUEUR_FLECHE * 0.3), Vector2(0, -LONGUEUR_FLECHE * 1.6)])
	trainee.width = 5.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.8, 0.7))
	g.set_color(1, Color(1, 0.95, 0.8, 0.0))
	trainee.gradient = g
	f.add_child(trainee)
	# Ombre portée au sol : la flèche se détache mieux de la pierre
	var ombre := Sprite2D.new()
	ombre.texture = load(TEX_FLECHE)
	ombre.scale = Vector2(0.5, 0.5)
	ombre.position = Vector2(5, 8).rotated(-f.rotation)
	ombre.modulate = Color(0, 0, 0, 0.45)
	f.add_child(ombre)
	var s := Sprite2D.new()
	s.texture = load(TEX_FLECHE)
	s.scale = Vector2(0.5, 0.5)
	f.add_child(s)
	couche_fleches.add_child(f)
	fleches.append({"noeud": f, "dir": dir, "vitesse": vitesse})


func _maj_fleches(delta: float) -> void:
	var torse := _torse()
	for fl in fleches.duplicate():
		var n: Node2D = fl["noeud"]
		var dir: Vector2 = fl["dir"]
		n.position += dir * fl["vitesse"] * delta
		# Touché ? (segment de la flèche contre le torse de Mark)
		if actif and invulnerable <= 0.0:
			var pointe := n.position + dir * LONGUEUR_FLECHE / 2.0
			var queue := n.position - dir * LONGUEUR_FLECHE / 2.0
			if Geometry2D.get_closest_point_to_segment(torse, queue, pointe).distance_to(torse) < RAYON_TOUCHE:
				fleches.erase(fl)
				n.queue_free()
				_touche()
				continue
		# Plantée dans le mur d'en face ?
		var p := n.position
		if (dir.x > 0.01 and p.x > DROITE) or (dir.x < -0.01 and p.x < GAUCHE) \
				or (dir.y > 0.01 and p.y > BAS) or (dir.y < -0.01 and p.y < HAUT):
			fleches.erase(fl)
			_planter(n)


func _planter(n: Node2D) -> void:
	n.get_child(0).visible = false   # plus de traînée
	_poussiere(n.position)
	if Time.get_ticks_msec() / 1000.0 - _dernier_impact > 0.07:
		_dernier_impact = Time.get_ticks_msec() / 1000.0
		_jouer(son_impact, -16.0, randf_range(0.85, 1.2))
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_property(n, "modulate:a", 0.0, 0.4)
	t.tween_callback(n.queue_free)


func _poussiere(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 8
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.45
	p.spread = 180.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color(0.75, 0.7, 0.62, 0.8)
	couche_fleches.add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)


# --- Blessure, victoire ---------------------------------------------------------------------

func _touche() -> void:
	invulnerable = 1.3
	GameState.perdre_vie()
	if GameState.vies <= 0:
		_jouer_fichier(SON_MORT, 0.0)  # dernier cœur perdu : son de mort
	else:
		_jouer_fichier(SON_BLESSURE, 0.0)
	flash.color = Color(0.9, 0.1, 0.1, 0.42)
	create_tween().tween_property(flash, "color:a", 0.0, 0.35)
	mark.self_modulate = Color(1, 0.3, 0.3)
	create_tween().tween_property(mark, "self_modulate", Color.WHITE, 0.4)
	_secousse(9.0)
	if GameState.vies <= 0:
		# Plus de cœur : Mark s'effondre, GameState ramène au début de l'aventure.
		actif = false
		_vider_salves()
		mark.play("idle_front")
		var t := create_tween()
		t.tween_property(mark, "rotation", PI / 2.0, 0.4)
		t.parallel().tween_property(mark, "modulate", Color(0.6, 0.4, 0.4, 0.8), 0.4)


func _victoire() -> void:
	actif = false
	_vider_salves()
	mark.play("idle_front")
	_jouer_fichier(SON_VICTOIRE, 0.0)
	flash.color = Color(0.46, 0.72, 0.16, 0.4)
	create_tween().tween_property(flash, "color:a", 0.0, 0.6)
	GameState.ajouter_objet("cle_2")
	await _annoncer("Tu as survécu aux arbalètes !", Color("9be37a"))
	terminer(true, 400 + GameState.vies * 100)


func _vider_salves() -> void:
	for v in volees:
		for m in v["marques"]:
			if is_instance_valid(m):
				m.queue_free()
	volees.clear()
	tirs_differes.clear()


func _secousse(force: float) -> void:
	var t := create_tween()
	for i in 5:
		var f := force * (1.0 - i / 5.0)
		t.tween_property(arene, "position", Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	t.tween_property(arene, "position", Vector2.ZERO, 0.04)


# --- Interface --------------------------------------------------------------------------------

func _creer_hud() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)

	var bandeau := ColorRect.new()
	bandeau.color = Color(0.04, 0.04, 0.06, 0.78)
	bandeau.size = Vector2(1280, 58)
	couche.add_child(bandeau)
	couche.add_child(_label("L'armurerie : esquive les salves de flèches !", Vector2(24, 6), 21))
	label_temps = _label("", Vector2(24, 31), 17)
	couche.add_child(label_temps)

	barre_fond = ColorRect.new()
	barre_fond.color = Color(0.18, 0.17, 0.2)
	barre_fond.position = Vector2(560, 24)
	barre_fond.size = Vector2(480, 12)
	couche.add_child(barre_fond)
	barre = ColorRect.new()
	barre.color = Color("c9a13b")
	barre.position = barre_fond.position
	barre.size = Vector2(0, 12)
	couche.add_child(barre)
	for s in [12.0, 26.0]:   # repères des paliers de difficulté
		var r := ColorRect.new()
		r.color = Color(1, 1, 1, 0.35)
		r.position = barre_fond.position + Vector2(480.0 * s / duree_secondes - 1.0, -3)
		r.size = Vector2(2, 18)
		couche.add_child(r)

	var coeurs := CoeursHud.new()
	coeurs.position = Vector2(1280 - 24 - GameState.VIES_MAX * 38, 12)
	couche.add_child(coeurs)

	var aide := _label("Flèches / ZQSD : se déplacer    Les traits rouges annoncent la prochaine salve",
			Vector2(0, 690), 15)
	aide.size = Vector2(1280, 24)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.modulate = Color(1, 1, 1, 0.75)
	couche.add_child(aide)

	label_annonce = _label("", Vector2(0, 300), 44)
	label_annonce.size = Vector2(1280, 80)
	label_annonce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_annonce.visible = false
	couche.add_child(label_annonce)

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	couche.add_child(flash)
	_maj_hud()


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
	var reste := maxf(0.0, duree_secondes - temps)
	label_temps.text = "Tiens bon : %d s" % ceili(reste)
	barre.size.x = barre_fond.size.x * _avancement()
	barre.color = Color("c9a13b") if palier == 0 else (Color("e08a3a") if palier == 1 else Color("d9452f"))


func _annoncer(texte: String, couleur: Color) -> void:
	label_annonce.text = texte
	label_annonce.add_theme_color_override("font_color", couleur)
	label_annonce.visible = true
	label_annonce.pivot_offset = label_annonce.size / 2.0
	label_annonce.scale = Vector2(0.6, 0.6)
	label_annonce.modulate.a = 1.0
	var t := create_tween()
	t.tween_property(label_annonce, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	t.tween_interval(1.0)
	t.tween_property(label_annonce, "modulate:a", 0.0, 0.3)
	await t.finished
	label_annonce.visible = false


# --- Sons -----------------------------------------------------------------------------------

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


func _jouer(flux: AudioStream, volume_db: float, hauteur := 1.0) -> void:
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = flux
	lecteur.volume_db = volume_db
	lecteur.pitch_scale = hauteur
	add_child(lecteur)
	lecteur.play()
	lecteur.finished.connect(lecteur.queue_free)


func _jouer_fichier(chemin: String, volume_db: float) -> void:
	if ResourceLoader.exists(chemin):
		_jouer(load(chemin), volume_db)


## Sifflement d'une salve : bruit filtré qui monte puis retombe (généré, aucun fichier).
func _generer_sifflement() -> AudioStreamWAV:
	var freq := 22050
	var n := int(freq * 0.32)
	var data := PackedByteArray()
	data.resize(n * 2)
	var filtre := 0.0
	for i in n:
		var t := float(i) / n
		filtre = filtre * 0.78 + randf_range(-1.0, 1.0) * 0.22
		var v := filtre * sin(PI * t) * 0.9
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	return _wav(data, freq)


## Impact sourd d'une flèche qui se plante dans le bois ou la pierre.
func _generer_impact() -> AudioStreamWAV:
	var freq := 22050
	var n := int(freq * 0.14)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / freq
		var v := sin(TAU * (150.0 - 300.0 * t) * t) * exp(-t * 32.0) + randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.4
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000))
	return _wav(data, freq)


func _wav(data: PackedByteArray, freq: int) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = freq
	w.stereo = false
	w.data = data
	return w
