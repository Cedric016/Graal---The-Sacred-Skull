extends Node
## Musique de fond des lieux (autoload « Musique »).
##
## Un seul lecteur qui survit aux changements de scène : la musique du donjon
## continue sans recommencer quand Mark passe d'une salle à l'autre.
##   Musique.jouer("res://assets/audio/music/music_dungeon.ogg")   # fondu, rien si déjà en cours
##   Musique.suspendre()   # minijeu : fondu puis pause (reprend au même endroit)
##   Musique.arreter()     # fondu puis arrêt (forêt, game over, menu)
##
## Les lieux choisissent leur musique dans lieu.gd (MUSIQUES).

const VOLUME := -9.0         # volume normal (dB)
const SILENCE := -50.0
const FONDU := 1.2

var _lecteur: AudioStreamPlayer
var _chemin := ""
var _tween: Tween


func _init() -> void:
	# créé dès le départ : une scène lancée seule (F6) peut appeler Musique avant son _ready
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lecteur = AudioStreamPlayer.new()
	_lecteur.volume_db = SILENCE
	add_child(_lecteur)


func jouer(chemin: String) -> void:
	if chemin == "":
		arreter()
		return
	if chemin == _chemin and _lecteur.playing and not _lecteur.stream_paused:
		_fondu(VOLUME)                 # déjà en cours : on s'assure juste du volume
		return
	if chemin == _chemin and _lecteur.stream_paused:
		_lecteur.stream_paused = false # reprise après un minijeu, au même endroit
		_fondu(VOLUME)
		return
	if not ResourceLoader.exists(chemin):
		push_warning("Musique introuvable : " + chemin)
		return
	var flux: AudioStream = load(chemin)
	if flux is AudioStreamOggVorbis:
		(flux as AudioStreamOggVorbis).loop = true
	_chemin = chemin
	_lecteur.stream = flux
	_lecteur.stream_paused = false
	_lecteur.volume_db = SILENCE
	_lecteur.play()
	_fondu(VOLUME)


## Fondu puis pause : la musique reprendra au même endroit avec jouer().
func suspendre() -> void:
	if not _lecteur.playing or _lecteur.stream_paused:
		return
	_fondu(SILENCE, 0.5).tween_callback(func(): _lecteur.stream_paused = true)


func arreter(duree := FONDU) -> void:
	if not _lecteur.playing:
		_chemin = ""
		return
	_fondu(SILENCE, duree).tween_callback(func():
		_lecteur.stop()
		_chemin = "")


## Menu pause : la musique baisse (sans s'arrêter), puis revient.
func assourdir(oui: bool) -> void:
	if _lecteur.playing and not _lecteur.stream_paused:
		_fondu(VOLUME - 12.0 if oui else VOLUME, 0.25)


func en_cours() -> String:
	return _chemin if _lecteur.playing and not _lecteur.stream_paused else ""


func _fondu(cible: float, duree := FONDU) -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_lecteur, "volume_db", cible, duree)
	return _tween
