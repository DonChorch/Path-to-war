extends SceneTree
## Guarda la música y los efectos cifrados en git: -s scripts/music_pack.gd -- guardar | abrir. Los términos de ElevenLabs no dejan ofrecerlos sueltos.
## `guardar` solo necesita la clave pública; `abrir`, la privada: variable FIRMA o `firma.clave`.

const PACK: String = "res://musica.cifrada"
const FOLDERS: PackedStringArray = ["res://resources/music", "res://resources/sfx"]


func _initialize() -> void:
	var done: bool = false
	match " ".join(OS.get_cmdline_user_args()):
		"guardar":
			done = _save()
		"abrir":
			done = _open()
	print("SONIDO bien" if done else "FALLO sonido: faltan archivos, el paquete o la clave")
	quit(0 if done else 1)


func _save() -> bool:
	var sounds: Dictionary[String, PackedByteArray] = {}
	for folder: String in FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".mp3"):
				sounds[folder.path_join(file)] = FileAccess.get_file_as_bytes(folder.path_join(file))
	for track: StringName in Music.LOOP_AT:
		if not sounds.has("%s/%s.mp3" % [FOLDERS[0], track]):
			return false
	for effect: StringName in Sfx.GAIN:
		if not sounds.has("%s/%s.mp3" % [FOLDERS[1], effect]):
			return false
	var plain: PackedByteArray = var_to_bytes(sounds)
	plain.resize(ceili(plain.size() / 16.0) * 16)
	var crypto := Crypto.new()
	var secret: PackedByteArray = crypto.generate_random_bytes(48)
	var public := CryptoKey.new()
	if public.load_from_string(Updater.PUBLIC_KEY, true) != OK:
		return false
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, secret.slice(0, 32), secret.slice(32))
	var pack := FileAccess.open(PACK, FileAccess.WRITE)
	return pack != null and pack.store_var([crypto.encrypt(public, secret), aes.update(plain)])


func _open() -> bool:
	var text: String = OS.get_environment("FIRMA")
	if text == "":
		text = FileAccess.get_file_as_string("res://firma.clave")
	var key := CryptoKey.new()
	var file := FileAccess.open(PACK, FileAccess.READ)
	if file == null or key.load_from_string(text) != OK:
		return false
	var box: Array = file.get_var()
	var secret: PackedByteArray = Crypto.new().decrypt(key, box[0])
	if secret.size() != 48:
		return false
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, secret.slice(0, 32), secret.slice(32))
	var sounds: Dictionary = bytes_to_var(aes.update(box[1]))
	for folder: String in FOLDERS:
		DirAccess.make_dir_recursive_absolute(folder)
	for path: String in sounds:
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out == null or not out.store_buffer(sounds[path]):
			return false
	return not sounds.is_empty()
