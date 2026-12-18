extends Node
## État global du jeu (autoload « GameState »).
## Il mémorise l'avancement : drapeaux, objets, résultats des minijeux.
## Il définit aussi les touches du jeu (voir _creer_actions).

signal drapeau_pose(nom: String)
signal objet_ajoute(nom: String)
signal vies_changees(vies: int)

## Points de vie de Mark pour toute l'aventure. À 0, la partie recommence.
const VIES_MAX := 3
## Scène où l'aventure (re)commence.
const SCENE_DEPART := "res://scenes/foret.tscn"
## Les trois minijeux qui donnent une clé, dans l'ordre (clé 1, 2, 3).
const MINIJEUX_CLES := ["explosifs", "armurerie", "laboratoire"]

## Drapeaux : petites informations vrai/faux (ex. "parle_rado").
var drapeaux: Dictionary = {}
## Objets collectés, dans l'ordre d'obtention.
var inventaire: Array[String] = []
## Résultats des minijeux : nom -> { "reussi": bool, "score": int }
var minijeux: Dictionary = {}

## Repère (Marker2D) où le joueur apparaît dans la prochaine scène.
var point_arrivee := ""
## Scène à rejoindre à la fin d'un minijeu.
var lieu_retour := ""
## Nom du minijeu en cours (fixé par le lieu avant le lancement).
var minijeu_en_cours := ""
## Points de vie restants.
var vies := VIES_MAX
## Vrai entre la mort de Mark et le retour au début (les minijeux s'arrêtent).
var fin_de_partie := false


func _ready() -> void:
	_creer_actions()


# --- Drapeaux ---------------------------------------------------------------

func poser_drapeau(nom: String, valeur: bool = true) -> void:
	drapeaux[nom] = valeur
	drapeau_pose.emit(nom)


func a_drapeau(nom: String) -> bool:
	return drapeaux.get(nom, false)


# --- Objets -----------------------------------------------------------------

func ajouter_objet(nom: String) -> void:
	if nom in inventaire:
		return
	inventaire.append(nom)
	objet_ajoute.emit(nom)


func a_objet(nom: String) -> bool:
	return nom in inventaire


# --- Minijeux ---------------------------------------------------------------

## Appelée par un minijeu à sa fin. Pose aussi le drapeau
## "minijeu_<nom>_reussi" quand le défi est réussi.
func enregistrer_minijeu(nom: String, reussi: bool, score: int) -> void:
	var deja_reussi := minijeu_reussi(nom)
	minijeux[nom] = {"reussi": reussi or deja_reussi, "score": score}
	if reussi:
		# Mark emporte la clé du minijeu (objet « cle_N ») : il la posera sur l'autel.
		var n := MINIJEUX_CLES.find(nom)
		if n >= 0:
			ajouter_objet("cle_%d" % (n + 1))
		poser_drapeau(drapeau_minijeu(nom))


func minijeu_tente(nom: String) -> bool:
	return minijeux.has(nom)


func minijeu_reussi(nom: String) -> bool:
	if not minijeux.has(nom):
		return false
	return minijeux[nom]["reussi"]


func drapeau_minijeu(nom: String) -> String:
	return "minijeu_" + nom + "_reussi"


# --- Clés ------------------------------------------------------------------------

## Numéros (1 à 3) des clés que Mark porte sur lui (obtenues, pas encore posées).
func cles_portees() -> Array[int]:
	var out: Array[int] = []
	for n in range(1, MINIJEUX_CLES.size() + 1):
		if a_objet("cle_%d" % n) and not a_drapeau("cle_%d_posee" % n):
			out.append(n)
	return out


## Nombre de clés déjà posées sur l'autel de la grande salle.
func cles_posees() -> int:
	var total := 0
	for n in range(1, MINIJEUX_CLES.size() + 1):
		if a_drapeau("cle_%d_posee" % n):
			total += 1
	return total


# --- Points de vie -----------------------------------------------------------

## Retire un point de vie. À 0, Mark s'effondre et l'aventure recommence.
func perdre_vie(nombre: int = 1) -> void:
	if fin_de_partie or vies <= 0:
		return
	vies = maxi(0, vies - nombre)
	vies_changees.emit(vies)
	if vies == 0:
		_perdre_partie()


func _perdre_partie() -> void:
	fin_de_partie = true
	# laisse le temps à Mark de s'effondrer (AnimationMort.DUREE) avant le dialogue
	await get_tree().create_timer(AnimationMort.DUREE + 0.5).timeout
	await Dialogue.jouer("partie_perdue")
	reinitialiser()
	Transition.aller_vers(SCENE_DEPART)


# --- Divers -----------------------------------------------------------------

func reinitialiser() -> void:
	drapeaux.clear()
	inventaire.clear()
	minijeux.clear()
	point_arrivee = ""
	lieu_retour = ""
	minijeu_en_cours = ""
	vies = VIES_MAX
	fin_de_partie = false
	vies_changees.emit(vies)


## Définit les touches par code : flèches, ZQSD/WASD (position physique des
## touches, donc valable en AZERTY et en QWERTY), E / Espace / Entrée.
func _creer_actions() -> void:
	var touches := {
		"haut": [KEY_UP, KEY_W],
		"bas": [KEY_DOWN, KEY_S],
		"gauche": [KEY_LEFT, KEY_A],
		"droite": [KEY_RIGHT, KEY_D],
		"interagir": [KEY_E, KEY_SPACE, KEY_ENTER],
	}
	for action in touches:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in touches[action]:
			var evenement := InputEventKey.new()
			evenement.physical_keycode = code as Key
			InputMap.action_add_event(action, evenement)
