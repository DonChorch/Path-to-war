class_name Updater
extends Node
## Actualiza el juego exportado desde las publicaciones de GitHub: solo al abrirlo; después, avisa y espera el botón del menú.
## Solo instala lo firmado con la clave del autor: ni GitHub ni la red alcanzan para colar otra cosa.

signal changed

const LATEST: String = "https://api.github.com/repos/DonChorch/Path-to-war/releases/latest"
const DOWNLOADS: String = "https://github.com/DonChorch/Path-to-war/releases/download/"
## Nombres de cuando el juego se llamaba Path to War, igual que el texto de `digest`: cambiarlos deja sin actualizaciones a las versiones ya repartidas.
const PACK: String = "PathToWar.zip"
const FOLDER: String = "PathToWar/"
const EXE: String = "path_to_war.exe"
## Lo único que se reemplaza.
const FILES: PackedStringArray = [EXE, "EOSSDK-Win64-Shipping.dll", "libeosg.windows.template_release.x86_64.dll", "xaudio2_9redist.dll"]
const MAX_BYTES: int = 300 * 1024 * 1024
## Milisegundos entre búsquedas con el menú abierto. GitHub admite 60 por hora.
const EVERY: int = 10 * 60 * 1000
## Mitad pública de `firma.clave`. Cambiarla deja sin actualizaciones a las versiones ya repartidas.
const PUBLIC_KEY: String = """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAyt5dh6eAdGonIDu7V2iW
IBulrbdw9l5H5GfpAwsD0daH1vlXxfzd4zlcuPgr77VzGz0TL3gg29rBtOaf3hD+
GFQ9Ret2VyzT84rArI+5EP0nUuOeuwajlvgMVioiGYh7+BgqrIwVNwNn2NULPv/y
d4HuYO4Jv8RQwCR4PabMVrYj0TyDB356gWLFP6BjbXCn2piGRgTdh0YUc71nSSgy
lC4jQxA3bSeYFA5pFStFiMeM0anS2HUB6vMab5KhTtSg6WWtLi9EKH6roApeelgs
hqtuCZPkEq8wxQoIBklQLas2XDehDsvMMb3on+XBfPYtORKYUmqx3vV+tZUMsqgO
ZzSNIcjMIG48eo7YxgqPyPPR1m9lVUeCP8Q/gKulKhjEkZ1XJQ0ytGekAfFEKQKA
0xJqkiQqIcG1xvuZmvxzF8yeJ8PVVcpnzxptn2frdMj76Rr9ilCAohUJ5vQwjYvY
lXu4CVb6nmCSEu9eG8gppHqe+xOypWUcBmDU7U+AVP+hAgMBAAE=
-----END PUBLIC KEY-----
"""

static var link: Updater

## Lo que muestra el menú.
var status: String = ""
## Versión nueva que espera el botón, o vacío.
var available: String = ""
var updating: bool = false
var searching: bool = false
var _searched_at: int = 0
var _http: HTTPRequest
var _version: String = ""
var _ready_pack: String = ""


## En el editor no hace nada.
static func begin(tree: SceneTree) -> void:
	if link != null or not OS.has_feature("template") or not OS.has_feature("windows"):
		return
	link = Updater.new()
	tree.root.add_child.call_deferred(link)


static func current() -> String:
	return ProjectSettings.get_setting("application/config/version")


func _ready() -> void:
	for file: String in FILES:
		DirAccess.remove_absolute(_place(OS.get_executable_path().get_base_dir(), file) + ".old")
	await _search()
	update()


## Reinicia solo desde el menú y sin sala abierta: nunca corta una partida.
func _process(_dt: float) -> void:
	if updating and _http != null and _http.get_body_size() > 4096:
		_say(tr("Actualizando a la versión %s: %d %%") % [_version, _http.get_downloaded_bytes() * 100.0 / _http.get_body_size()])
	if Net.link != null or not get_tree().current_scene is MainMenu:
		return
	if _ready_pack == "":
		if not updating and not searching and Time.get_ticks_msec() - _searched_at > EVERY:
			_search()
		return
	var pack: String = _ready_pack
	_ready_pack = ""
	var done: bool = install(pack, OS.get_executable_path().get_base_dir())
	DirAccess.remove_absolute(pack)
	if not done:
		available = _version
		_say(tr("Hay una versión nueva (%s), pero no se pudo instalar en la carpeta del juego.") % _version)
		return
	OS.set_restart_on_exit(true)
	get_tree().quit()


func _say(text: String) -> void:
	if text != status:
		status = text
		changed.emit()


## Búsqueda pedida con el botón: a diferencia de la automática, siempre dice cómo le fue.
func look() -> void:
	if searching or updating:
		return
	_say("")
	var answer: String = await _search()
	if available == "" and not updating:
		_say(tr("No se pudo buscar. Revisa la conexión.") if answer == "" else tr("Ya tienes la última versión (%s)") % current())


## Sin internet o sin publicaciones se juega igual, sin avisos. Devuelve la respuesta de GitHub, o vacío.
func _search() -> String:
	searching = true
	changed.emit()
	var answer: String = (await _get_bytes(LATEST, 1024 * 1024)).get_string_from_utf8()
	var found: String = newer(answer)
	searching = false
	_searched_at = Time.get_ticks_msec()
	# El botón pudo empezar a bajar mientras tanto.
	if found != "" and not updating:
		available = found
		# Borra un «ya tienes la última» que dejó de ser cierto.
		status = ""
	changed.emit()
	return answer


## La versión publicada, si es más nueva que esta; si no, vacío.
static func newer(answer: String) -> String:
	var json := JSON.new()
	json.parse(answer)
	if not json.data is Dictionary or not json.data.get("tag_name") is String:
		return ""
	var version: String = str(json.data["tag_name"]).trim_prefix("v")
	return version if number(version) > number(current()) else ""


## Baja la versión disponible y la comprueba; `_process` la instala y reinicia.
func update() -> void:
	if available == "" or updating:
		return
	var version: String = available
	available = ""
	updating = true
	_say(tr("Actualizando a la versión %s") % version)
	var signature: PackedByteArray = Marshalls.base64_to_raw((await _get_bytes(DOWNLOADS + "v%s/%s.firma" % [version, PACK], 4096)).get_string_from_ascii().strip_edges())
	_version = version
	var path: String = ProjectSettings.globalize_path("user://actualizacion.zip")
	await _get_bytes(DOWNLOADS + "v%s/%s" % [version, PACK], MAX_BYTES, path)
	var key := CryptoKey.new()
	key.load_from_string(PUBLIC_KEY, true)
	if not verify(path, version, signature, key):
		DirAccess.remove_absolute(path)
		available = version
		updating = false
		_say(tr("No se pudo comprobar la versión {0}. Sigues con la {1}.").format([version, current()]))
		return
	_ready_pack = path
	updating = false
	_say(tr("Versión %s lista: se instala al volver al menú.") % version)


## Descarga a memoria, o a `path`. Vacío si algo falla.
func _get_bytes(url: String, limit: int, path: String = "") -> PackedByteArray:
	var http := HTTPRequest.new()
	http.use_threads = true
	http.body_size_limit = limit
	http.download_file = path
	# El límite de tiempo cuenta la descarga entera: solo sirve para lo chico.
	http.timeout = 15.0 if path == "" else 1800.0
	add_child(http)
	_http = http
	var out: PackedByteArray = []
	if http.request(url, ["User-Agent: PathToWar", "Accept: */*"]) == OK:
		var answer: Array = await http.request_completed
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
			out = answer[3]
	http.queue_free()
	if _http == http:
		_http = null
	return out


## «1.2.3» como número comparable; -1 si no tiene esa forma.
static func number(version: String) -> int:
	if RegEx.create_from_string("^\\d{1,4}\\.\\d{1,4}\\.\\d{1,4}$").search(version) == null:
		return -1
	var parts: PackedStringArray = version.split(".")
	return (parts[0].to_int() * 10000 + parts[1].to_int()) * 10000 + parts[2].to_int()


## Lo que se firma: incluye la versión, así un paquete viejo no pasa por nuevo.
static func digest(path: String, version: String) -> PackedByteArray:
	return ("PathToWar %s %s" % [version, FileAccess.get_sha256(path)]).sha256_buffer()


static func verify(path: String, version: String, signature: PackedByteArray, key: CryptoKey) -> bool:
	if signature.is_empty() or not FileAccess.file_exists(path):
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, digest(path, version), signature, key)


static func _place(folder: String, file: String) -> String:
	return folder.path_join(OS.get_executable_path().get_file() if file == EXE and OS.has_feature("template") else file)


## Cambia los archivos del juego. Windows deja renombrar un programa abierto, no sobrescribirlo.
## Si algo falla, deja todo como estaba.
static func install(pack: String, folder: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(pack) != OK:
		return false
	var good: bool = true
	for file: String in FILES:
		var bytes: PackedByteArray = zip.read_file(FOLDER + file) if zip.file_exists(FOLDER + file) else PackedByteArray()
		var out: FileAccess = FileAccess.open(_place(folder, file) + ".new", FileAccess.WRITE) if good and not bytes.is_empty() else null
		good = out != null and out.store_buffer(bytes)
		if out != null:
			out.close()
	zip.close()
	var swapped: PackedStringArray = []
	for file: String in FILES:
		if not good:
			break
		var place: String = _place(folder, file)
		if FileAccess.file_exists(place):
			good = DirAccess.rename_absolute(place, place + ".old") == OK
		if good:
			swapped.append(place)
			good = DirAccess.rename_absolute(place + ".new", place) == OK
	if not good:
		for place: String in swapped:
			DirAccess.remove_absolute(place)
			DirAccess.rename_absolute(place + ".old", place)
		for file: String in FILES:
			DirAccess.remove_absolute(_place(folder, file) + ".new")
	return good
