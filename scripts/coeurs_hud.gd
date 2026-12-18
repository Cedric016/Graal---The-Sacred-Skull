class_name CoeursHud
extends HBoxContainer
## Les cœurs de Mark (points de vie), à poser dans un CanvasLayer.
## Se met à jour tout seul quand GameState.vies change.
##   var coeurs := CoeursHud.new()
##   coeurs.position = Vector2(1150, 12)
##   couche.add_child(coeurs)

const TEXTURE := "res://assets/images/cartes/objets/coeur.png"

var _coeurs: Array[TextureRect] = []
var _plein: AtlasTexture
var _vide: AtlasTexture


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var planche: Texture2D = load(TEXTURE)
	_plein = AtlasTexture.new()
	_plein.atlas = planche
	_plein.region = Rect2(0, 0, 16, 16)
	_vide = AtlasTexture.new()
	_vide.atlas = planche
	_vide.region = Rect2(16, 0, 16, 16)
	for i in GameState.VIES_MAX:
		var c := TextureRect.new()
		c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		c.custom_minimum_size = Vector2(32, 32)
		c.stretch_mode = TextureRect.STRETCH_SCALE
		c.pivot_offset = Vector2(16, 16)
		add_child(c)
		_coeurs.append(c)
	GameState.vies_changees.connect(_maj)
	_maj(GameState.vies)


func _maj(vies: int) -> void:
	for i in _coeurs.size():
		var etait_plein := _coeurs[i].texture == _plein
		_coeurs[i].texture = _plein if i < vies else _vide
		if etait_plein and i >= vies:  # le cœur qui vient de se vider sursaute
			var t := create_tween()
			t.tween_property(_coeurs[i], "scale", Vector2(1.6, 1.6), 0.08)
			t.tween_property(_coeurs[i], "scale", Vector2.ONE, 0.18)
