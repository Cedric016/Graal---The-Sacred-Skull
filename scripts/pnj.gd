class_name Pnj
extends Interactif
## Personnage non joueur. Une pression sur E lance son dialogue.
##
## dialogue_id    : dialogue joué par défaut (identifiant dans dialogues.json)
## dialogue_apres : dialogue joué quand le drapeau « drapeau_apres » est posé
##                  (par exemple après la réussite d'un minijeu)

@export var nom_affiche := "PNJ"
@export var dialogue_id := ""
@export var dialogue_apres := ""
@export var drapeau_apres := ""
@export var couleur := Color("E4572E")


func interagir() -> void:
	var id := dialogue_id
	if dialogue_apres != "" and GameState.a_drapeau(drapeau_apres):
		id = dialogue_apres
	if id != "":
		_animer("parle")
		await Dialogue.jouer(id)
		_animer("idle")


## Avec un enfant « Sprite » (AnimatedSprite2D) qui a les animations « idle » et
## « parle », le personnage s'anime pendant qu'il parle.
func _animer(nom: String) -> void:
	var sprite := get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(nom):
		sprite.play(nom)


func _draw() -> void:
	# Avec un enfant « Sprite » (AnimatedSprite2D), on ne dessine pas le rond.
	if not has_node("Sprite"):
		draw_circle(Vector2.ZERO, 22, couleur)
		draw_arc(Vector2.ZERO, 22, 0, TAU, 32, Color("222E76"), 3.0)
		draw_circle(Vector2(-7, -5), 3, Color("222E76"))
		draw_circle(Vector2(7, -5), 3, Color("222E76"))
	if etiquette_externe == null:
		dessiner_textes(self)


func dessiner_textes(ci: CanvasItem) -> void:
	var hauteur := hauteur_texte if has_node("Sprite") else 34.0
	_dessiner_texte(nom_affiche, Vector2(0, -hauteur), ci)
	_dessiner_invite(ci)
