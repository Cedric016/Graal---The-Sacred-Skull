class_name Sauvegarde
extends RefCounted
## Fichier de sauvegarde du jeu (un seul emplacement, au format JSON).
## Le contenu est préparé et relu par GameState (sauvegarder / continuer) :
## ce script ne fait que lire, vérifier, écrire et supprimer le fichier.
##
## Emplacement : user://sauvegarde.json (Godot : Projet > Ouvrir le dossier des données).

## À augmenter si le format change : les anciennes sauvegardes sont alors ignorées.
const VERSION := 1

## Modifiable pour les tests, afin de ne pas toucher à la vraie partie.
static var chemin := "user://sauvegarde.json"


static func existe() -> bool:
	return not lire().is_empty()


## Contenu de la sauvegarde, ou {} si elle est absente, abîmée ou d'une autre version.
static func lire() -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(chemin)) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	if not d.get("version") is float or int(d["version"]) != VERSION:
		return {}
	for cle in ["drapeaux", "minijeux"]:
		if not d.get(cle) is Dictionary:
			return {}
	if not d.get("inventaire") is Array or not d.get("vies") is float or d["vies"] < 1.0:
		return {}
	for m in d["minijeux"].values():
		if not m is Dictionary or not m.get("reussi") is bool:
			return {}
	if not d.get("scene") is String or not ResourceLoader.exists(d["scene"], "PackedScene"):
		return {}
	return d


## Écrit d'abord un fichier temporaire : une coupure n'abîme pas la sauvegarde précédente.
static func ecrire(d: Dictionary) -> bool:
	d["version"] = VERSION
	var temporaire := chemin + ".tmp"
	var f := FileAccess.open(temporaire, FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde impossible : " + error_string(FileAccess.get_open_error()))
		return false
	var ecrit := f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var erreur := DirAccess.rename_absolute(temporaire, chemin) if ecrit else ERR_FILE_CANT_WRITE
	if erreur != OK:
		push_warning("Sauvegarde impossible : " + error_string(erreur))
	return erreur == OK


static func supprimer() -> void:
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(chemin)
