class_name Controls
extends RefCounted
## Mapa de teclas. Se registra en código: una tabla corta en vez de eventos serializados.

const KEYS: Dictionary[StringName, Array] = {
	&"up": [KEY_W, KEY_UP], &"down": [KEY_S, KEY_DOWN], &"left": [KEY_A, KEY_LEFT], &"right": [KEY_D, KEY_RIGHT],
	&"boost": [KEY_SHIFT], &"fire": [KEY_SPACE], &"orbit": [KEY_E], &"shields": [KEY_F],
	&"stealth": [KEY_C], &"scream": [KEY_X], &"antiplague": [KEY_V], &"warp": [KEY_G],
	&"diplomacy": [KEY_Q], &"comms": [KEY_T], &"zoom": [KEY_Z],
	&"pause": [KEY_ESCAPE, KEY_P],
	&"weapon_1": [KEY_1], &"weapon_2": [KEY_2], &"weapon_3": [KEY_3],
	&"weapon_4": [KEY_4], &"weapon_5": [KEY_5], &"weapon_6": [KEY_6],
}


static func setup() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


static func key_name(action: StringName) -> String:
	return OS.get_keycode_string(KEYS[action][0])
