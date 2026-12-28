"""Crea los efectos del juego con ElevenLabs. Gasta créditos: solo genera los que faltan.
Uso: python scripts/make_sounds.py [--check] [nombre ...]   (borra un .mp3 para rehacerlo)"""
import json, pathlib, re, sys, urllib.error, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "resources" / "sfx"
URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
SOUNDS = {
    "laser": (0.5, "Short sci-fi laser cannon shot, crisp and punchy, slight metallic tail"),
    "torpedo": (1.2, "Space torpedo launch, deep thump, then a fast rocket whoosh"),
    "plasma": (1.0, "Heavy plasma cannon, electric charge snap and thick burning discharge"),
    "mine": (0.8, "Space mine released, mechanical clunk and a soft arming beep"),
    "neutron": (1.5, "Neutron bomb launch, low ominous hum rising into a heavy release"),
    "plague": (1.5, "Biological bomb launch, pressurized hiss with a wet, unsettling texture"),
    "boom": (1.8, "Medium spaceship explosion, deep impact, debris, short tail"),
    "boom_big": (3.5, "Massive capital ship explosion, layered blasts, long sub-bass rumble"),
    "nuke": (4.0, "Planet hit by nuclear blast seen from orbit, muffled huge boom, long decay"),
    "hit": (0.5, "Energy shield absorbing a hit, electric crackle and dull thud"),
    "shield_down": (1.2, "Energy shield collapsing, glassy shatter and power-down sweep"),
    "alert": (1.0, "Spaceship cockpit warning alarm, two urgent tones, clean"),
    "warp": (2.5, "Warp jump, rising energy charge, then a powerful whoosh into silence"),
    "dock": (1.0, "Ship entering orbit, soft thruster burst and magnetic lock"),
    "stealth": (1.2, "Cloaking device turning on, shimmering downward sweep fading out"),
    "scream": (1.8, "Alien sonic weapon, distorted piercing energy screech"),
    "fleet": (3.0, "Battle fleet departing, several heavy engines igniting, deep war horn"),
    "click": (0.5, "Minimal futuristic interface click, soft and dry"),
    "deny": (0.5, "Futuristic interface error, two short low buzzes"),
    "coin": (0.6, "Futuristic credits transaction, light digital chime"),
    "colony": (1.8, "New colony founded, warm hopeful synth chime"),
    "ambience": (20.0, "Deep space ambience, dark evolving drone, distant ship hum, seamless loop, no melody"),
    "victory": (5.0, "Epic orchestral sci-fi victory sting, brass and synths"),
    "defeat": (5.0, "Somber sci-fi defeat sting, low strings and fading synth"),
    # Introducción (`MenuIntro.CUES`).
    "intro_space": (9.0, "Dark cinematic deep space atmosphere, ominous low drone slowly growing in tension, no melody, no percussion"),
    "intro_arrive": (3.5, "Colossal capital starship gliding past the camera and braking, deep rumbling engines, metal hull groaning, cinematic sub bass"),
    "intro_charge": (2.7, "Superweapon charging up, energy rising steadily in pitch and intensity with electric crackle, building to an abrupt peak at the very end"),
    "intro_fire": (2.6, "Gigantic cannon blast firing a blazing fireball, instant thunderous boom at the start, then a roaring flaming projectile rushing away with lightning crackle"),
    "intro_fly": (2.2, "Enormous burning meteor roaring through the air, continuous fierce fire and wind roar growing louder and closer until the end"),
    "intro_impact": (1.5, "Massive fireball slamming into a planet, instant crushing impact, then rock crust cracking and splitting under pressure"),
    "intro_burn": (2.4, "Firestorm igniting and engulfing an entire planet, roaring flames spreading fast and swelling louder, deep rumble building up to a climax at the end"),
    "intro_burst": (6.0, "Planet exploding and breaking apart, instant apocalyptic explosion at the start, huge sub bass shockwave, tearing rock, debris, long rumbling decay"),
}


def main() -> int:
    match = re.search(r'^api_key\s*=\s*"([^"]*)"', (ROOT / "elevenlabs_clave.cfg").read_text(encoding="utf-8-sig"), re.M)
    key = match[1].strip() if match else ""
    if not key.isascii() or len(key) < 20:
        print("Falta la clave en elevenlabs_clave.cfg")
        return 1
    names = [a for a in sys.argv[1:] if a != "--check"] or list(SOUNDS)
    unknown = [n for n in names if n not in SOUNDS]
    if unknown:
        print("No conozco:", *unknown)
        return 1
    if "--check" in sys.argv:
        print("Clave presente. Faltan:", *[n for n in names if not (OUT / f"{n}.mp3").exists()])
        return 0
    OUT.mkdir(exist_ok=True)
    for name in names:
        path = OUT / f"{name}.mp3"
        if path.exists():
            continue
        seconds, text = SOUNDS[name]
        body = json.dumps({"text": text, "duration_seconds": seconds, "loop": name == "ambience"}).encode()
        request = urllib.request.Request(URL, body, {"xi-api-key": key, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=90) as answer:
                data = answer.read()
                cost = answer.headers.get("character-cost", "?")
        except urllib.error.HTTPError as error:
            # Sin créditos o sin permiso: se para aquí, sin insistir.
            print(f"{name}: error {error.code}", error.read(400).decode("utf8", "replace").replace(key, "***"))
            return 1
        except OSError as error:
            print(f"{name}: sin conexión ({error})")
            return 1
        path.write_bytes(data)
        print(f"{name}: {len(data) // 1024} KB, créditos {cost}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
