extends Minijeu
## Minijeu du laboratoire : reconstituer la clé brisée (épreuve d'assemblage).
##
## Règles :
##   - les morceaux de la clé sont éparpillés sur l'établi, certains à l'envers ;
##   - clic gauche : saisir et déplacer un morceau ;
##   - clic droit ou molette (ou R pendant qu'on le tient) : le tourner d'un quart de tour ;
##   - un morceau posé au bon endroit, dans le bon sens, s'emboîte avec un déclic ;
##   - deux faux fragments en fer rouillé sont piégés : les poser sur la clé coûte un cœur.
## Toutes les pièces en place = la clé est reconstituée (défi réussi).
##
## Pièces générées par tools/preparer_puzzle.py (assets/images/cartes/puzzle/).
## Pour tester seul : ouvrir scenes/minijeux/minijeu_laboratoire.tscn et lancer avec F6.

const DOSSIER := "res://assets/images/cartes/puzzle/"
const CENTRE_CLE := Vector2(640, 345)          # centre de la silhouette, sur le tapis
const ZONE_TAPIS := Rect2(324, 160, 632, 364)
const TOLERANCE := 34.0                        # distance d'emboîtement (pixels)
const EMPLACEMENTS := [
	Vector2(160, 220), Vector2(160, 420), Vector2(170, 610),
	Vector2(1120, 220), Vector2(1120, 420), Vector2(1110, 610),
	Vector2(500, 625), Vector2(790, 625),
]
const MUSIQUE := "res://assets/audio/music/music_minigame.ogg"
const SON_VICTOIRE := "res://assets/audio/ui/ui_victory.wav"
const SON_BLESSURE := "res://assets/audio/player/status/player_hurt.wav"

var pieces: Array = []      # {sprite, image, cible, vraie, posee, depart}
var tenue: Variant = null   # pièce en main (Dictionary) ou null
var decalage_main := Vector2.ZERO
var posees := 0
var total := 0
var actif := false
var aide_rotation_vue := false
var aide_faux_vue := false

var plateau: Node2D
var silhouette: Sprite2D
var label_progression: Label
var label_conseil: Label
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

	var places: Array = EMPLACEMENTS.duplicate()
	places.shuffle()
	var tournees := 0
	for i in liste.size():
		var d: Dictionary = liste[i]
		var s := Sprite2D.new()
		s.texture = load(DOSSIER + d["fichier"])
		s.position = places[i]
		# Plus de la moitié des vraies pièces arrivent de travers
		if randf() < 0.65 or (d["vraie"] and tournees < 3):
			s.rotation_degrees = [90, 180, 270].pick_random()
			if d["vraie"]:
				tournees += 1
		var ombre := Sprite2D.new()
		ombre.texture = s.texture
		ombre.modulate = Color(0, 0, 0, 0.35)
		ombre.show_behind_parent = true
		s.add_child(ombre)
		plateau.add_child(s)
		pieces.append({"sprite": s, "ombre": ombre, "image": s.texture.get_image(), "cible": d["cible"],
				"vraie": d["vraie"], "posee": false, "depart": places[i]})
		_maj_ombre(pieces[-1], 4.0)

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


func _maj_ombre(p: Dictionary, hauteur: float) -> void:
	var s: Sprite2D = p["sprite"]
	(p["ombre"] as Sprite2D).position = Vector2(hauteur, hauteur * 1.4).rotated(-s.rotation)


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
	btn.disabled = true
	btn.scale = Vector2.ONE

	if est_bon:
		var idx: int = fragments_valides
		fragments_valides += 1
		btn.modulate = Color(0.35, 0.85, 0.45, 1.0)
		_jouer_son("res://assets/audio/pickup.wav")

		if idx < slots_cle.size() and not slots_deja_animes[idx]:
			slots_deja_animes[idx] = true
			slots_cle[idx].pivot_offset = slots_cle[idx].size * 0.5
			slots_cle[idx].color = Color(0.95, 0.78, 0.18, 1.0)
			var t_slot := create_tween()
			t_slot.tween_property(slots_cle[idx], "scale", Vector2(1.18, 1.18), 0.08)
			t_slot.tween_property(slots_cle[idx], "scale", Vector2.ONE, 0.12)

		_mettre_a_jour_hud()
		if fragments_valides >= fragments_requis:
			_finir(true)
	else:
		GameState.perdre_vie()
		vies = GameState.vies
		btn.modulate = Color(0.9, 0.25, 0.25, 1.0)
		_jouer_son("res://assets/audio/hurt.wav")
		rect_flash.color = Color(0.9, 0.15, 0.15, 0.45)
		var t_flash := create_tween()
		t_flash.tween_property(rect_flash, "color:a", 0.0, 0.28)
		_secouer_ecran()
		_mettre_a_jour_hud()
		if vies <= 0:
			# Plus de cœur : GameState ramène au début de l'aventure.
			actif = false
			return


func _mettre_a_jour_hud() -> void:
	label_progression.text = "Clé : " + str(fragments_valides) + " / " + str(fragments_requis)
	label_vies.text = "Cœurs : " + str(maxi(0, vies)) + " / " + str(GameState.VIES_MAX)


func _secouer_ecran() -> void:
	var pos_init := racine_ui.position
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
