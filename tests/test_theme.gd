extends TestCase
## La paleta existe entera y nadie escribe colores ni fuentes fuera del tema.

const EXPECTED: Dictionary[StringName, String] = {
	&"space": "070a14", &"nebula": "1c1036", &"dust": "0e243b", &"border": "263554",
	&"text": "eaf1ff", &"text_dim": "8b9bb8", &"player": "2ee6ff", &"neutral": "7c8aa5",
	&"rival_a": "ff4d6d", &"rival_b": "ffb703", &"rival_c": "b36bff", &"shield": "4cc9f0",
	&"energy": "a8ff60", &"alert": "ff3355", &"mineral": "ffd166",
	&"city": "ffc46b", &"hull": "9aa9c2", &"hull_dark": "2b3650", &"rival_d": "3dffa8", &"rival_e": "ff8a3d",
	&"charge": "c58bff", &"gas": "b3f029", &"glow_terran": "ffcc73", &"glow_krath": "993d0a", &"glow_veyl": "ccccff",
	&"glow_dromar": "ff6114", &"glow_syndar": "1af2cc", &"glow_oolu": "4de6f2",
}


func test_palette_matches_style_guide() -> void:
	for name: StringName in EXPECTED:
		eq(Palette.color(name).to_html(false), EXPECTED[name], str(name))


func test_no_hardcoded_colors_or_fonts() -> void:
	var pattern := RegEx.create_from_string("\\bColor\\(\\s*[\\d\".]|\\bColor\\.[A-Z]|Color8|from_hsv|#[0-9a-fA-F]{6}|SystemFont|FontFile|font_size\\s*=\\s*\\d")
	for folder: String in ["core", "view", "sim"]:
		for file: String in DirAccess.get_files_at("res://scripts/" + folder):
			if file.ends_with(".gd"):
				var text: String = FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, file])
				ok(pattern.search(text) == null, "color o fuente fija en " + file)
