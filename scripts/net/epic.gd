class_name Epic
extends RefCounted
## Sesión anónima en Epic Online Services. Solo sirve para conectar equipos sin abrir puertos.
## Los nodos del complemento se crean al usarlos: quien juega solo o en red local no contacta a Epic.

## No va a git, pero sí dentro del juego exportado: el SDK necesita estos datos en cada equipo.
const KEYS: String = "res://eos_claves.cfg"
const FIELDS: PackedStringArray = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const HOME: String = "res://addons/epic-online-services-godot/"
const NODES: Dictionary[String, String] = {"EOSGRuntime": "runtime.gd", "HPlatform": "heos/hplatform.gd", "HAuth": "heos/hauth.gd"}


## Identificador anónimo de este equipo, o vacío sin sesión.
static func user(tree: SceneTree) -> String:
	var auth: Node = tree.root.get_node_or_null(^"HAuth")
	return auth.product_user_id if auth != null else ""


## Inicia sesión si hace falta. Devuelve el problema para mostrar, o vacío si salió bien.
static func login(tree: SceneTree, title: String) -> String:
	if user(tree) != "":
		return ""
	var creds: HCredentials = _keys()
	if creds == null:
		return "Esta copia del juego no trae los datos de conexión con Epic."
	for name_: String in NODES:
		if not tree.root.has_node(name_):
			var node: Node = (load(HOME + NODES[name_]) as GDScript).new()
			node.name = name_
			tree.root.add_child(node)
	var platform: Node = tree.root.get_node(^"HPlatform")
	if not platform.is_ready():
		platform.flags = EOS.Platform.PlatformFlags.DisableOverlay
		if not await platform.setup_eos_async(creds):
			return "Epic no aceptó los datos del juego (%s)." % EOS.result_str(platform.last_result)
	var auth: Node = tree.root.get_node(^"HAuth")
	if not await auth.login_anonymous_async(title):
		if auth.last_result == EOS.Result.InvalidCredentials:
			return "Epic rechazó las claves de esta copia del juego."
		return "No se pudo entrar a Epic (%s). Revisa tu conexión a internet." % EOS.result_str(auth.last_result)
	return ""


static func _keys() -> HCredentials:
	var file := ConfigFile.new()
	if file.load(KEYS) != OK:
		return null
	var creds := HCredentials.new()
	creds.product_name = "Path to War"
	creds.product_version = str(Net.VERSION)
	for field: String in FIELDS:
		var value: String = str(file.get_value("eos", field, "")).strip_edges()
		if value == "":
			return null
		creds.set(field, value)
	return creds
