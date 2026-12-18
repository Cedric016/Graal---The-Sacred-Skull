extends Minijeu
## Minijeu du laboratoire : reconstituer la clé brisée (épreuve d'assemblage).
##
## Règles :
##   - les morceaux de la clé sont éparpillés sur l'établi, certains à l'envers ;
##   - clic gauche : saisir et déplacer un morceau ;
##   - clic droit ou molette (ou R pendant qu'on le tient) : le tourner d'un quart de tour ;
##   - un morceau posé au bon endroit, dans le bon sens, s'emboîte avec un déclic ;
##   - deux faux fragments en fer rouillé sont piégés : les poser sur la clé coûte un cœur ;
##   - un sablier de 40 secondes : s'il s'écoule, Mark perd un cœur et les morceaux
##     sont à nouveau dispersés (sablier neuf). À 0 cœur : game over.
## Toutes les pièces en place = la clé est reconstituée (défi réussi).
##
## Pièces générées par tools/preparer_puzzle.py (assets/images/cartes/puzzle/).
## Pour tester seul : ouvrir scenes/minijeux/minijeu_laboratoire.tscn et lancer avec F6.

const DOSSIER := "res://assets/images/cartes/puzzle/"
const CENTRE_CLE := Vector2(640, 345)          # centre de la silhouette, sur le tapis
const ZONE_TAPIS := Rect2(324, 160, 632, 364)
const TOLERANCE := 34.0                        # distance d'emboîtement (pixels)
const DUREE := 40.0                            # sablier (secondes)
const ALERTE := 10.0                           # le sablier rougit en dessous
const EMPLACEMENTS := [
	Vector2(160, 220), Vector2(160, 420), Vector2(170, 610),
	Vector2(1120, 220), Vector2(1120, 420), Vector2(1110, 610),
	Vector2(500, 625), Vector2(790, 625),
]
const MUSIQUE := "res://assets/audio/music/music_minigame.ogg"
const SON_VICTOIRE := "res://assets/audio/ui/ui_victory.wav"
const SON_BLESSURE := "res://assets/audio/player/status/player_hurt.wav"
const SON_MORT := "res://assets/audio/player/status/player_death.wav"

var pieces: Array = []      # {sprite, image, cible, vraie, posee, depart}
var tenue: Variant = null   # pièce en main (Dictionary) ou null
var decalage_main := Vector2.ZERO
var posees := 0
var total := 0
var actif := false
var aide_rotation_vue := false
var aide_faux_vue := false
var temps_restant := DUREE

var plateau: Node2D
var silhouette: Sprite2D
var label_progression: Label
var label_conseil: Label
var label_temps: Label
var sablier_fond: ColorRect
var sablier: ColorRect
var flash: ColorRect
var son_declic: AudioStreamWAV
var son_zap: AudioStreamWAV
var son_saisie: AudioStreamWAV


func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "laboratoire"
	RenderingServer.set_default_clear_color(Color("1a120c"))
	randomize()
	son_declic = _generer_declic()
	son_zap = _generer_zap()
	son_saisie = _generer_saisie()
	_construire()
	_creer_hud()
	_lancer_musique()
	actif = true


# --- Construction ---------------------------------------------------------------------

func _construire() -> void:
	plateau = Node2D.new()
	add_child(plateau)
	var etabli := Sprite2D.new()
	etabli.texture = load(DOSSIER + "etabli.png")
	etabli.centered = false
	etabli.scale = Vector2(2, 2)
	etabli.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plateau.add_child(etabli)

	# Objets du labo posés sur l'établi (sprites de l'équipe)
	for d in [["decorations/amphora_intact.png", Vector2(70, 120), 0.55],
			["decorations/amphora_broken.png", Vector2(1215, 125), 0.55],
			["relics/key_fragment_2.png", Vector2(1225, 700), 0.35]]:
		var s := Sprite2D.new()
		s.texture = load("res://assets/images/sprites/" + d[0])
		s.position = d[1]
		s.scale = Vector2(d[2], d[2])
		s.modulate = Color(0.85, 0.85, 0.85)
		plateau.add_child(s)

	silhouette = Sprite2D.new()
	silhouette.texture = load(DOSSIER + "silhouette.png")
	silhouette.position = CENTRE_CLE
	plateau.add_child(silhouette)

	var infos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + "pieces.json"))
	var taille := Vector2(infos["taille"][0], infos["taille"][1])
	var coin := CENTRE_CLE - taille / 2.0
	var liste := []
	for p in infos["pieces"]:
		liste.append({"fichier": p["fichier"], "cible": coin + Vector2(p["centre"][0], p["centre"][1]), "vraie": true})
	for f in infos["faux"]:
		liste.append({"fichier": f["fichier"], "cible": Vector2.ZERO, "vraie": false})
	total = infos["pieces"].size()

	for i in liste.size():
		var d: Dictionary = liste[i]
		var s := Sprite2D.new()
		s.texture = load(DOSSIER + d["fichier"])
		var ombre := Sprite2D.new()
		ombre.texture = s.texture
		ombre.modulate = Color(0, 0, 0, 0.35)
		ombre.show_behind_parent = true
		s.add_child(ombre)
		plateau.add_child(s)
		pieces.append({"sprite": s, "ombre": ombre, "image": s.texture.get_image(), "cible": d["cible"],
				"vraie": d["vraie"], "posee": false, "depart": Vector2.ZERO})
	_disperser()

	# Vignette et lueur de bougie
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.85, 0.55, 0.10))
	grad.set_color(1, Color(0, 0, 0, 0.55))
	grad.add_point(0.5, Color(0, 0, 0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.48)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 144
	var vignette := Sprite2D.new()
	vignette.texture = tex
	vignette.centered = false
	vignette.scale = Vector2(5, 5)
	vignette.z_index = 50
	plateau.add_child(vignette)


## Éparpille toutes les pièces autour du tapis, la plupart de travers.
func _disperser() -> void:
	var places: Array = EMPLACEMENTS.duplicate()
	places.shuffle()
	var tournees := 0
	posees = 0
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		var s: Sprite2D = p["sprite"]
		p["posee"] = false
		p["depart"] = places[i]
		(p["ombre"] as Sprite2D).visible = true
		s.position = places[i]
		s.scale = Vector2.ONE
		s.modulate = Color.WHITE
		s.rotation_degrees = 0.0
		# Plus de la moitié des vraies pièces arrivent de travers
		if randf() < 0.65 or (p["vraie"] and tournees < 3):
			s.rotation_degrees = [90, 180, 270].pick_random()
			if p["vraie"]:
				tournees += 1
		plateau.move_child(s, silhouette.get_index() + 1)
		_maj_ombre(p, 4.0)


func _maj_ombre(p: Dictionary, hauteur: float) -> void:
	var s: Sprite2D = p["sprite"]
	(p["ombre"] as Sprite2D).position = Vector2(hauteur, hauteur * 1.4).rotated(-s.rotation)


# --- Sablier ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not actif:
		return
	temps_restant = maxf(0.0, temps_restant - delta)
	_maj_sablier()
	if temps_restant <= 0.0:
		_temps_ecoule()


func _maj_sablier() -> void:
	var ratio := temps_restant / DUREE
	sablier.size.x = sablier_fond.size.x * ratio
	var alerte := temps_restant <= ALERTE
	sablier.color = Color("d9452f") if alerte else Color("c9a13b")
	if alerte:   # clignote quand il reste peu de temps
		sablier.modulate.a = 0.6 + 0.4 * absf(sin(Time.get_ticks_msec() / 1000.0 * 8.0))
	else:
		sablier.modulate.a = 1.0
	label_temps.text = "%d s" % ceili(temps_restant)
	label_temps.add_theme_color_override("font_color", Color("ff7a5c") if alerte else Color("f3efe6"))


## Sablier écoulé : un cœur en moins, la clé se disperse et tout recommence.
func _temps_ecoule() -> void:
	actif = false
	if tenue != null:
		_maj_ombre(tenue, 4.0)
		(tenue["sprite"] as Sprite2D).scale = Vector2.ONE
		tenue = null
	GameState.perdre_vie()
	_jouer(son_zap, -2.0)
	_jouer_fichier(SON_MORT if GameState.vies <= 0 else SON_BLESSURE, -4.0)
	flash.color = Color(0.9, 0.15, 0.1, 0.4)
	create_tween().tween_property(flash, "color:a", 0.0, 0.5)
	_secousse()
	if GameState.vies <= 0:
		return   # game over (GameState)
	await _conseil("Le sablier est vide ! Tu perds un cœur…", 1.6, Color("ff9a4a"))
	if GameState.fin_de_partie:
		return
	_disperser()
	_maj_hud()
	temps_restant = DUREE
	_maj_sablier()
	_conseil("Les morceaux se sont dispersés : recommence !", 1.8)
	actif = true


# --- Souris -----------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not actif:
		return
	var souris: Vector2 = (event as InputEventMouse).position if event is InputEventMouse \
			else plateau.get_global_mouse_position()
	if event is InputEventMouseButton and event.pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_LEFT:
			_saisir(souris)
		elif b == MOUSE_BUTTON_RIGHT or b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			var p: Variant = tenue if tenue != null else _piece_sous(souris)
			if p != null:
				_tourner(p, -90.0 if b == MOUSE_BUTTON_WHEEL_UP else 90.0)
	elif event is InputEventMouseButton and not event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_lacher()
	elif event is InputEventMouseMotion and tenue != null:
		var s: Sprite2D = tenue["sprite"]
		s.position = (souris + decalage_main).clamp(Vector2(30, 80), Vector2(1250, 700))
	elif event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_R and tenue != null:
		_tourner(tenue, 90.0)


## Pièce libre sous la souris (test au pixel près, la plus haute d'abord).
func _piece_sous(pos: Vector2) -> Variant:
	var candidates := pieces.filter(func(p): return not p["posee"])
	candidates.sort_custom(func(a, b): return a["sprite"].get_index() > b["sprite"].get_index())
	for p in candidates:
		var s: Sprite2D = p["sprite"]
		var local := s.to_local(pos) + s.texture.get_size() / 2.0
		var img: Image = p["image"]
		if local.x >= 0 and local.y >= 0 and local.x < img.get_width() and local.y < img.get_height():
			if img.get_pixelv(Vector2i(local)).a > 0.2:
				return p
	return null


func _saisir(pos: Vector2) -> void:
	var p: Variant = _piece_sous(pos)
	if p == null:
		return
	tenue = p
	var s: Sprite2D = p["sprite"]
	plateau.move_child(s, plateau.get_child_count() - 2)   # au-dessus des autres, sous la vignette
	decalage_main = s.position - pos
	_jouer(son_saisie, -12.0, randf_range(0.9, 1.1))
	var t := create_tween()
	t.tween_property(s, "scale", Vector2(1.08, 1.08), 0.08)
	_maj_ombre(p, 12.0)


func _lacher() -> void:
	if tenue == null:
		return
	var p: Dictionary = tenue
	tenue = null
	var s: Sprite2D = p["sprite"]
	create_tween().tween_property(s, "scale", Vector2.ONE, 0.08)
	_maj_ombre(p, 4.0)
	if p["vraie"]:
		var bon_sens := is_zero_approx(fposmod(s.rotation_degrees, 360.0)) \
				or is_equal_approx(fposmod(s.rotation_degrees, 360.0), 360.0)
		if s.position.distance_to(p["cible"]) < TOLERANCE:
			if bon_sens:
				_emboiter(p)
			else:
				_refuser(s)
	elif _sur_la_cle(s.position):
		_piege(p)


func _tourner(p: Dictionary, angle: float) -> void:
	if p["posee"]:
		return
	var s: Sprite2D = p["sprite"]
	var cible := snappedf(s.rotation_degrees + angle, 90.0)
	_jouer(son_saisie, -16.0, 1.4)
	var t := create_tween()
	t.tween_property(s, "rotation_degrees", cible, 0.12).set_trans(Tween.TRANS_BACK)
	t.tween_callback(func():
		s.rotation_degrees = fposmod(cible, 360.0)
		_maj_ombre(p, 12.0 if tenue == p else 4.0))


func _sur_la_cle(pos: Vector2) -> bool:
	var r := Rect2(CENTRE_CLE - silhouette.texture.get_size() / 2.0, silhouette.texture.get_size())
	return r.grow(10).has_point(pos)


# --- Résultats d'un placement ------------------------------------------------------------

func _emboiter(p: Dictionary) -> void:
	p["posee"] = true
	posees += 1
	var s: Sprite2D = p["sprite"]
	(p["ombre"] as Sprite2D).visible = false
	plateau.move_child(s, silhouette.get_index() + 1)       # sous les pièces encore libres
	var t := create_tween()
	t.tween_property(s, "position", p["cible"], 0.09).set_trans(Tween.TRANS_QUAD)
	t.tween_property(s, "scale", Vector2(1.06, 1.06), 0.05)
	t.tween_property(s, "scale", Vector2.ONE, 0.1)
	s.modulate = Color(1.7, 1.5, 1.0)
	create_tween().tween_property(s, "modulate", Color.WHITE, 0.5)
	_jouer(son_declic, -4.0, randf_range(0.95, 1.1))
	_etincelles(p["cible"])
	_maj_hud()
	if posees >= total:
		_victoire()


func _refuser(s: Sprite2D) -> void:
	# « Pas dans ce sens » : la pièce frétille sur place
	var base := s.rotation_degrees
	var t := create_tween()
	for a in [6.0, -6.0, 4.0, 0.0]:
		t.tween_property(s, "rotation_degrees", base + a, 0.05)
	if not aide_rotation_vue:
		aide_rotation_vue = true
		_conseil("C'est le bon endroit, mais pas le bon sens : tourne-la (clic droit ou molette).")


func _piege(p: Dictionary) -> void:
	var s: Sprite2D = p["sprite"]
	GameState.perdre_vie()
	_jouer(son_zap, -2.0)
	_jouer_fichier(SON_MORT if GameState.vies <= 0 else SON_BLESSURE, -4.0)  # dernier cœur : son de mort
	flash.color = Color(0.9, 0.15, 0.1, 0.4)
	create_tween().tween_property(flash, "color:a", 0.0, 0.35)
	s.modulate = Color(1.8, 0.6, 0.4)
	var t := create_tween()
	t.tween_property(s, "modulate", Color.WHITE, 0.4)
	t.parallel().tween_property(s, "position", p["depart"], 0.4).set_trans(Tween.TRANS_BACK)
	_secousse()
	if not aide_faux_vue:
		aide_faux_vue = true
		_conseil("Ce fragment est en fer rouillé : il n'appartient pas à la clé, et il est piégé !")
	if GameState.vies <= 0:
		actif = false   # GameState ramène au début de l'aventure


func _victoire() -> void:
	actif = false
	await get_tree().create_timer(0.45).timeout
	var infos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + "pieces.json"))
	var taille := Vector2(infos["taille"][0], infos["taille"][1])
	var decalage := Vector2(infos["decalage_halo"][0], infos["decalage_halo"][1])
	# La clé se ressoude : les jointures disparaissent sous une lueur dorée
	var cle := Sprite2D.new()
	cle.texture = load(DOSSIER + "cle_lumineuse.png")
	cle.centered = false
	cle.position = CENTRE_CLE - taille / 2.0 - decalage
	cle.modulate.a = 0.0
	plateau.add_child(cle)
	plateau.move_child(cle, silhouette.get_index() + 1 + total)
	var t := create_tween()
	t.tween_property(cle, "modulate:a", 1.0, 0.6)
	for p in pieces:
		if p["vraie"]:
			t.parallel().tween_property(p["sprite"], "modulate:a", 0.0, 0.6)
	_jouer_fichier(SON_VICTOIRE, 0.0)
	flash.color = Color(1, 0.85, 0.4, 0.35)
	create_tween().tween_property(flash, "color:a", 0.0, 0.8)
	for i in 6:
		_etincelles(CENTRE_CLE + Vector2(randf_range(-200, 200), randf_range(-70, 70)))
	await _conseil("La clé est reconstituée !", 1.8, Color("ffd76a"))
	terminer(true, 600 + GameState.vies * 100 + int(temps_restant) * 10)


# --- Effets --------------------------------------------------------------------------------

func _etincelles(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 14
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.spread = 180.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 140.0
	p.gravity = Vector2(0, 120)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color(1, 0.86, 0.4)
	p.z_index = 40
	plateau.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _secousse() -> void:
	var t := create_tween()
	for i in 5:
		var f := 8.0 * (1.0 - i / 5.0)
		t.tween_property(plateau, "position", Vector2(randf_range(-f, f), randf_range(-f, f)), 0.035)
	t.tween_property(plateau, "position", Vector2.ZERO, 0.04)


# --- Interface ------------------------------------------------------------------------------

func _creer_hud() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	var bandeau := ColorRect.new()
	bandeau.color = Color(0.05, 0.03, 0.02, 0.78)
	bandeau.size = Vector2(1280, 58)
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(bandeau)
	var titre := _label("Le laboratoire : reconstitue la clé brisée", Vector2(24, 4), 24)
	titre.theme_type_variation = &"Titre"
	couche.add_child(titre)
	label_progression = _label("", Vector2(24, 30), 20)
	couche.add_child(label_progression)

	var coeurs := CoeursHud.new()
	coeurs.position = Vector2(1280 - 24 - GameState.VIES_MAX * 38, 12)
	couche.add_child(coeurs)

	# Sablier : barre dorée qui se vide (rouge à la fin), secondes à droite
	var titre_sablier := _label("Sablier", Vector2(640, 4), 20)
	couche.add_child(titre_sablier)
	sablier_fond = ColorRect.new()
	sablier_fond.color = Color(0.2, 0.15, 0.12)
	sablier_fond.position = Vector2(640, 34)
	sablier_fond.size = Vector2(330, 10)
	sablier_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(sablier_fond)
	sablier = ColorRect.new()
	sablier.position = sablier_fond.position
	sablier.size = sablier_fond.size
	sablier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(sablier)
	label_temps = _label("", Vector2(980, 20), 22)
	label_temps.size = Vector2(70, 30)
	couche.add_child(label_temps)

	var aide := _label("Clic gauche : saisir et déplacer    Clic droit / molette : tourner    Seuls les fragments en or appartiennent à la clé",
			Vector2(0, 690), 18)
	aide.size = Vector2(1280, 26)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.modulate = Color(1, 1, 1, 0.8)
	couche.add_child(aide)

	label_conseil = _label("", Vector2(0, 104), 26)
	label_conseil.size = Vector2(1280, 40)
	label_conseil.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_conseil.theme_type_variation = &"Titre"
	label_conseil.visible = false
	couche.add_child(label_conseil)

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	couche.add_child(flash)
	_maj_hud()
	_maj_sablier()


func _label(texte: String, pos: Vector2, taille: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Color("f3efe6"))
	l.add_theme_color_override("font_outline_color", Color("14161f"))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _maj_hud() -> void:
	label_progression.text = "Morceaux en place : %d / %d" % [posees, total]


func _conseil(texte: String, duree := 2.6, couleur := Color("f3efe6")) -> void:
	label_conseil.text = texte
	label_conseil.add_theme_color_override("font_color", couleur)
	label_conseil.visible = true
	label_conseil.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(duree)
	t.tween_property(label_conseil, "modulate:a", 0.0, 0.4)
	await t.finished
	label_conseil.visible = false


# --- Sons ------------------------------------------------------------------------------------

func _lancer_musique() -> void:
	if not ResourceLoader.exists(MUSIQUE):
		return
	var flux: AudioStream = load(MUSIQUE)
	if flux is AudioStreamOggVorbis:
		(flux as AudioStreamOggVorbis).loop = true
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = flux
	lecteur.volume_db = -14.0
	lecteur.pitch_scale = 0.9     # plus calme : on réfléchit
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


## Déclic métallique d'une pièce qui s'emboîte (généré, aucun fichier).
func _generer_declic() -> AudioStreamWAV:
	return _synthese(0.18, func(t: float) -> float:
		return (sin(TAU * 1900.0 * t) * 0.5 + sin(TAU * 2850.0 * t) * 0.35) * exp(-t * 28.0) \
				+ randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.5)


## Grésillement du piège.
func _generer_zap() -> AudioStreamWAV:
	return _synthese(0.35, func(t: float) -> float:
		var scie := fposmod(t * 95.0, 1.0) * 2.0 - 1.0
		return (scie * 0.5 + randf_range(-1.0, 1.0) * 0.5) * exp(-t * 7.0))


## Frottement léger quand on saisit ou tourne une pièce.
func _generer_saisie() -> AudioStreamWAV:
	return _synthese(0.08, func(t: float) -> float:
		return randf_range(-1.0, 1.0) * sin(PI * t / 0.08) * 0.5)


func _synthese(duree: float, onde: Callable) -> AudioStreamWAV:
	var freq := 22050
	var n := int(freq * duree)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(onde.call(float(i) / freq), -1.0, 1.0) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = freq
	w.stereo = false
	w.data = data
	return w
