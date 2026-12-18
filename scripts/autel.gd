extends Interactif
## Autel de la grande salle : Mark y dépose les clés qu'il porte.
## Il suffit de le toucher avec des clés en poche (ou d'appuyer sur E).
## Quand les trois clés sont posées : drapeau « autel_complet » (la grille de la relique se lève).
## Enfants attendus : Sprite (autel vide), SpriteActif (autel complet), Cle1, Cle2, Cle3.

const SON_CLE := "res://assets/audio/interactions/key_pickup.wav"
const SON_GRILLE := "res://assets/audio/interactions/secret_door.wav"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(corps: Node2D) -> void:
	if corps.is_in_group("joueur") and not GameState.cles_portees().is_empty() \
			and not Dialogue.actif and not Transition.occupe:
		interagir()


func interagir() -> void:
	if Dialogue.actif:
		return
	if GameState.a_drapeau("autel_complet"):
		await Dialogue.jouer("autel_fini")
		return
	var portees := GameState.cles_portees()
	if portees.is_empty():
		await Dialogue.jouer("autel_vide")
		return
	for n in portees:
		GameState.poser_drapeau("cle_%d_posee" % n)
		_jouer(SON_CLE)
		var cle := get_node_or_null("Cle%d" % n) as Node2D
		if cle:
			var echelle := cle.scale
			cle.scale = echelle * 1.8
			create_tween().tween_property(cle, "scale", echelle, 0.35).set_trans(Tween.TRANS_BACK)
	if GameState.cles_posees() >= GameState.MINIJEUX_CLES.size():
		await Dialogue.jouer("autel_complet")
		_jouer(SON_GRILLE)
		GameState.poser_drapeau("autel_complet")
	else:
		await Dialogue.jouer("autel_pose")


func _jouer(chemin: String) -> void:
	if not ResourceLoader.exists(chemin):
		return
	var son := AudioStreamPlayer.new()
	son.stream = load(chemin)
	add_child(son)
	son.play()
	son.finished.connect(son.queue_free)
