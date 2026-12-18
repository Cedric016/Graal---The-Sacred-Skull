class_name Obscurite
extends Node
## Obscurité des salles du donjon, ajoutée par lieu.gd (LIEUX_SOMBRES).
##
##   - CanvasModulate : la salle est plongée dans la pénombre (pas le noir complet) ;
##   - la lampe de Mark : une lumière chaude qui le suit et vacille un peu ;
##   - les torches murales (nœuds « Torche… » du décor) éclairent leurs alentours ;
##   - lueurs faibles sur la stèle, l'autel et la relique, pour les repérer ;
##   - les noms (étiquettes, objets, PNJ, sorties) sont redessinés au-dessus de
##     l'obscurité, pour rester lisibles.
##
## Réglages : AMBIANCE (plus clair = on voit mieux), rayons et intensités ci-dessous.

const AMBIANCE := Color(0.27, 0.25, 0.34)            # lumière ambiante (bleutée, froide)

const LAMPE_COULEUR := Color(1.0, 0.82, 0.55)
const LAMPE_RAYON := 250.0
const LAMPE_ENERGIE := 1.15

const TORCHE_COULEUR := Color(1.0, 0.58, 0.25)
const TORCHE_RAYON := 190.0
const TORCHE_ENERGIE := 1.25
const FLAMME := Vector2(0, -82)                     # flamme par rapport au pied de la torche

var _lieu: Node
var _torches: Array[PointLight2D] = []
var _lampe: PointLight2D
var _temps := 0.0
var _bruit := FastNoiseLite.new()
static var _texture: GradientTexture2D


func _ready() -> void:
	_lieu = get_parent()
	_bruit.frequency = 2.2
	_bruit.seed = randi()
	# Les nœuds de la scène doivent être prêts (joueur placé, objets créés)
	_installer.call_deferred()


func _installer() -> void:
	var nuit := CanvasModulate.new()
	nuit.color = AMBIANCE
	_lieu.add_child(nuit)

	# Torches murales
	var decor := _lieu.get_node_or_null("Decor")
	if decor:
		for n in decor.get_children():
			if n.name.begins_with("Torche"):
				var l := _lumiere(TORCHE_COULEUR, TORCHE_RAYON, TORCHE_ENERGIE)
				l.position = (n as Node2D).position + FLAMME
				_lieu.add_child(l)
				_torches.append(l)

	# Lampe de Mark
	var joueur := _lieu.get_node_or_null("Joueur") as Node2D
	if joueur:
		_lampe = _lumiere(LAMPE_COULEUR, LAMPE_RAYON, LAMPE_ENERGIE)
		_lampe.position = Vector2(0, -30)
		joueur.add_child(_lampe)

	# Lueurs des objets importants
	for nom in ["Borne", "Autel", "Relique"]:
		var objet := _lieu.get_node_or_null(nom) as Node2D
		if objet:
			var c := Color(0.55, 1.0, 0.6) if nom == "Borne" else Color(1.0, 0.82, 0.4)
			var l := _lumiere(c, 110.0, 0.55)
			l.position = Vector2(0, -40)
			objet.add_child(l)

	_etiquettes_au_dessus()


## Noms au-dessus de l'obscurité : une couche à part (le CanvasModulate n'agit
## que sur la couche du jeu). Le jeu n'a pas de caméra : mêmes coordonnées.
func _etiquettes_au_dessus() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 1
	couche.name = "EtiquettesLumineuses"
	_lieu.add_child(couche)
	var etiquettes := _lieu.get_node_or_null("Etiquettes")
	if etiquettes:
		etiquettes.reparent(couche)
	for n in _lieu.find_children("*", "Area2D", true, false):
		if n.get("etiquette_externe") != null or not n.has_method("dessiner_textes"):
			continue
		var e := EtiquetteExterne.new()
		e.cible = n
		couche.add_child(e)
		n.etiquette_externe = e
		n.queue_redraw()


func _process(delta: float) -> void:
	_temps += delta
	# Les flammes vacillent (chacune à son rythme), la lampe un tout petit peu
	for i in _torches.size():
		var v := _bruit.get_noise_2d(_temps * 6.0, i * 37.0)
		_torches[i].energy = TORCHE_ENERGIE + v * 0.35
		_torches[i].texture_scale = TORCHE_RAYON / 128.0 * (1.0 + v * 0.05)
	if _lampe:
		_lampe.energy = LAMPE_ENERGIE + _bruit.get_noise_2d(_temps * 3.0, 500.0) * 0.12


func _lumiere(couleur: Color, rayon: float, energie: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _texture_lumiere()
	l.texture_scale = rayon / 128.0
	l.color = couleur
	l.energy = energie
	return l


## Halo rond, doux sur les bords (partagé par toutes les lumières).
static func _texture_lumiere() -> GradientTexture2D:
	if _texture == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
		_texture = GradientTexture2D.new()
		_texture.gradient = g
		_texture.width = 256
		_texture.height = 256
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(1.0, 0.5)
	return _texture


## Dessine le nom d'un objet (Interactif, PNJ, Sortie) à sa position, au-dessus du noir.
class EtiquetteExterne extends Node2D:
	var cible: Node2D

	func _process(_delta: float) -> void:
		if not is_instance_valid(cible):
			queue_free()
			return
		global_position = cible.global_position
		visible = cible.is_visible_in_tree()

	func _draw() -> void:
		if is_instance_valid(cible):
			cible.dessiner_textes(self)
