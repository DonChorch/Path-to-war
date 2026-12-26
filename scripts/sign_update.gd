extends SceneTree
## Firma una publicación: -s scripts/sign_update.gd -- <zip> <versión>. Escribe `<zip>.firma`.
## La clave privada sale de la variable FIRMA o de `firma.key`.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var text: String = OS.get_environment("FIRMA")
	if text == "":
		text = FileAccess.get_file_as_string("res://firma.key")
	var key := CryptoKey.new()
	var public := CryptoKey.new()
	if args.size() != 2 or args[1] != Updater.current() or key.load_from_string(text) != OK or public.load_from_string(Updater.PUBLIC_KEY, true) != OK:
		print("FALLO firma: falta la clave o la versión no es %s" % Updater.current())
		quit(1)
		return
	var zip := ZIPReader.new()
	if zip.open(args[0]) != OK or not Array(Updater.FILES).all(func(file: String) -> bool: return zip.file_exists(Updater.FOLDER + file)):
		print("FALLO firma: el paquete no tiene los archivos donde el juego los busca")
		quit(1)
		return
	zip.close()
	var signature: PackedByteArray = Crypto.new().sign(HashingContext.HASH_SHA256, Updater.digest(args[0], args[1]), key)
	if not Updater.verify(args[0], args[1], signature, public):
		print("FALLO firma: la clave no es la del juego")
		quit(1)
		return
	var out := FileAccess.open(args[0] + ".firma", FileAccess.WRITE)
	out.store_string(Marshalls.raw_to_base64(signature))
	out.close()
	print("FIRMA bien: %s" % args[1])
	quit()
