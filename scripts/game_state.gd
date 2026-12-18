extends Node
## État global du jeu (autoload « GameState »).
## Il mémorise l'avancement : drapeaux, objets, résultats des minijeux.
## Il sauvegarde la partie automatiquement (voir « Sauvegarde » plus bas).
## Il définit aussi les touches du jeu (voir _creer_actions).

signal drapeau_pose(nom: String)
signal objet_ajoute(nom: String)
signal vies_changees(vies: int)

## Points de vie de Mark pour toute l'aventure. À 0, la partie recommence.
const VIES_MAX := 3
## Scène où l'aventure (re)commence.
const SCENE_DEPART := "res://scenes/foret.tscn"
const SCENE_MENU := "res://scenes/menu_principal.tscn"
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

## Vrai pour une partie lancée depuis le menu : elle est sauvegardée.
## Faux pour une scène testée seule avec F6 : elle n'écrase pas la sauvegarde.
var partie_active := false
## Position exacte de Mark à la reprise (Vector2), ou null : repère habituel.
var position_reprise: Variant = null
## Dernier lieu visité, où la partie reprendra.
var _scene_lieu := ""
var _titre_lieu := ""
var _a_sauvegarder := false


func _ready() -> void:
	_creer_actions()


func _process(_delta: float) -> void:
	if _a_sauvegarder:
		sauvegarder()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:     # fenêtre fermée avec la croix
		sauvegarder()


# --- Drapeaux ---------------------------------------------------------------

func poser_drapeau(nom: String, valeur: bool = true) -> void:
	drapeaux[nom] = valeur
	_a_sauvegarder = true
	drapeau_pose.emit(nom)


func a_drapeau(nom: String) -> bool:
	return drapeaux.get(nom, false)


# --- Objets -----------------------------------------------------------------

func ajouter_objet(nom: String) -> void:
	if nom in inventaire:
		return
	inventaire.append(nom)
	_a_sauvegarder = true
	objet_ajoute.emit(nom)


func a_objet(nom: String) -> bool:
	return nom in inventaire


# --- Minijeux ---------------------------------------------------------------

## Appelée par un minijeu à sa fin. Pose aussi le drapeau
## "minijeu_<nom>_reussi" quand le défi est réussi.
func enregistrer_minijeu(nom: String, reussi: bool, score: int) -> void:
	var deja_reussi := minijeu_reussi(nom)
	minijeux[nom] = {"reussi": reussi or deja_reussi, "score": score}
	_a_sauvegarder = true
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
	_a_sauvegarder = true
	vies_changees.emit(vies)
	if vies == 0:
		terminer_partie()
		_perdre_partie()


func _perdre_partie() -> void:
	fin_de_partie = true
	# laisse le temps à Mark de s'effondrer (AnimationMort.DUREE) avant l'écran de game over
	await get_tree().create_timer(AnimationMort.DUREE + 0.4).timeout
	var ecran_present := get_tree().root.get_children().any(func(n): return n is EcranGameOver)
	if ecran_present:
		return
	# Phrase sous le titre : 1re ligne du dialogue « partie_perdue » (modifiable dans le JSON)
	var texte := "Mark s'effondre. Le donjon garde ses secrets... pour cette fois."
	var d: Dictionary = Dialogue._donnees.get("partie_perdue", {})
	if not d.get("lignes", []).is_empty():
		texte = str(d["lignes"][0])
	var choix := await EcranGameOver.afficher(get_tree(), texte)
	reinitialiser()
	partie_active = choix == EcranGameOver.RECOMMENCER
	Transition.aller_vers(SCENE_DEPART if choix == EcranGameOver.RECOMMENCER else SCENE_MENU, 0.6)
	await get_tree().create_timer(0.65).timeout     # rideau fermé : on retire l'écran
	for n in get_tree().root.get_children():
		if n is EcranGameOver:
			n.queue_free()


# --- Sauvegarde ----------------------------------------------------------------
#
# La partie est sauvegardée à chaque changement (lieu, drapeau, objet, cœur, minijeu),
# et quand on quitte. Jamais pendant un dialogue ou un fondu : ses effets ne sont pas
# encore tous appliqués. La demande attend alors la fin.

func nouvelle_partie() -> void:
	reinitialiser()
	partie_active = true
	Transition.aller_vers(SCENE_DEPART, 0.8)


## Reprend la partie sauvegardée. Renvoie false s'il n'y en a pas d'utilisable.
func continuer() -> bool:
	var d := Sauvegarde.lire()
	if d.is_empty():
		return false
	reinitialiser()
	drapeaux = d["drapeaux"]
	for objet in d["inventaire"]:
		inventaire.append(str(objet))
	minijeux = d["minijeux"]
	vies = clampi(int(d["vies"]), 1, VIES_MAX)
	vies_changees.emit(vies)
	var p: Variant = d.get("position")
	if p is Array and p.size() == 2 and p[0] is float and p[1] is float:
		position_reprise = Vector2(p[0], p[1])
	partie_active = true
	Transition.aller_vers(d["scene"], 0.8)
	return true


## Appelée par chaque lieu à son ouverture.
func entrer_lieu(scene: String, titre: String) -> void:
	_scene_lieu = scene
	_titre_lieu = titre
	_a_sauvegarder = true


## Écrit la partie tout de suite, si c'est possible. Dans un minijeu, la reprise se
## fera dans la salle de la stèle.
func sauvegarder() -> void:
	if not partie_active or _scene_lieu == "" or fin_de_partie or Dialogue.actif or Transition.occupe:
		return
	_a_sauvegarder = false
	var d := {
		"scene": _scene_lieu, "titre": _titre_lieu, "vies": vies, "cles": cles_posees() + cles_portees().size(),
		"drapeaux": drapeaux, "inventaire": inventaire, "minijeux": minijeux,
	}
	var joueur := get_tree().get_first_node_in_group("joueur") as Node2D
	if joueur:
		d["position"] = [joueur.position.x, joueur.position.y]
	Sauvegarde.ecrire(d)


## L'aventure est finie (mort de Mark ou fin de l'histoire) : plus rien à continuer.
func terminer_partie() -> void:
	if partie_active:
		partie_active = false
		Sauvegarde.supprimer()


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
	partie_active = false
	position_reprise = null
	_scene_lieu = ""
	_titre_lieu = ""
	_a_sauvegarder = false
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
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in touches:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in touches[action]:
			var evenement := InputEventKey.new()
			evenement.physical_keycode = code as Key
			InputMap.action_add_event(action, evenement)
