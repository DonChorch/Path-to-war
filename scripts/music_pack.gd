extends SceneTree
## Guarda la música cifrada en git: -s scripts/music_pack.gd -- guardar | abrir. Los términos de ElevenLabs no dejan ofrecer los temas sueltos.
## `guardar` solo necesita la clave pública; `abrir`, la privada: variable FIRMA o `firma.clave`.

const PACK: String = "res://musica.cifrada"
const PLACE: String = "res://resources/music/%s.mp3"


func _initialize() -> void:
	var done: bool = false
	match " ".join(OS.get_cmdline_user_args()):
		"guardar":
			done = _save()
		"abrir":
			done = _open()
	print("MÚSICA bien" if done else "FALLO música: faltan los temas, el paquete o la clave")
	quit(0 if done else 1)


func _save() -> bool:
	var songs: Dictionary[StringName, PackedByteArray] = {}
	for track: StringName in Music.LOOP_AT:
		songs[track] = FileAccess.get_file_as_bytes(PLACE % track)
		if songs[track].is_empty():
			return false
	var plain: PackedByteArray = var_to_bytes(songs)
	plain.resize(ceili(plain.size() / 16.0) * 16)
	var crypto := Crypto.new()
	var secret: PackedByteArray = crypto.generate_random_bytes(48)
	var public := CryptoKey.new()
	if public.load_from_string(Updater.PUBLIC_KEY, true) != OK:
		return false
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, secret.slice(0, 32), secret.slice(32))
	var file := FileAccess.open(PACK, FileAccess.WRITE)
	return file != null and file.store_var([crypto.encrypt(public, secret), aes.update(plain)])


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
	var songs: Dictionary = bytes_to_var(aes.update(box[1]))
	DirAccess.make_dir_recursive_absolute("res://resources/music")
	for track: StringName in Music.LOOP_AT:
		var out := FileAccess.open(PLACE % track, FileAccess.WRITE)
		if out == null or not songs.has(track) or not out.store_buffer(songs[track]):
			return false
	return true
