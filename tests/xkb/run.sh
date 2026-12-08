#!/bin/bash
# Compile the "wierd" XKB layouts from this repo (not ~/.config) with
# libxkbcommon and check what keys type: the M3 layer, the ZMK tweaks and the
# F-key fixes. Needs python3 and libxkbcommon.
set -u

ROOT=$(cd "${0%/*}/../.." && pwd)
XKB_DIR="$ROOT/home/dot_config/xkb" exec python3 - <<'PY'
import ctypes, os, sys

lib = ctypes.CDLL("libxkbcommon.so.0")
lib.xkb_context_new.restype = ctypes.c_void_p
lib.xkb_context_new.argtypes = [ctypes.c_int]
lib.xkb_context_include_path_append.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
lib.xkb_keymap_new_from_names.restype = ctypes.c_void_p
lib.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int]
lib.xkb_state_new.restype = ctypes.c_void_p
lib.xkb_state_new.argtypes = [ctypes.c_void_p]
lib.xkb_state_unref.argtypes = [ctypes.c_void_p]
lib.xkb_state_update_key.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int]
lib.xkb_state_key_get_one_sym.restype = ctypes.c_uint32
lib.xkb_state_key_get_one_sym.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
lib.xkb_keysym_get_name.argtypes = [ctypes.c_uint32, ctypes.c_char_p, ctypes.c_size_t]
lib.xkb_state_mod_name_is_active.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]


class RuleNames(ctypes.Structure):
    _fields_ = [(f, ctypes.c_char_p) for f in ("rules", "model", "layout", "variant", "options")]


ctx = lib.xkb_context_new(1)  # XKB_CONTEXT_NO_DEFAULT_INCLUDES
lib.xkb_context_include_path_append(ctx, os.environ["XKB_DIR"].encode())
lib.xkb_context_include_path_append(ctx, b"/usr/share/X11/xkb")

# evdev keycodes + 8
KEY = {
    "`": 49, "q": 24, "w": 25, "e": 26, "r": 27, "t": 28, "y": 29, "u": 30, "i": 31, "o": 32, "p": 33,
    "a": 38, "s": 39, "d": 40, "f": 41, "g": 42, "h": 43, "j": 44, "k": 45, "l": 46, ";": 47, "'": 48,
    "z": 52, "x": 53, "c": 54, "v": 55, "b": 56, "n": 57, "m": 58, ",": 59, ".": 60, "/": 61,
    "shift": 50, "alt": 64, "caps": 66, "ralt": 108,
    "f12": 96, "f20": 198, "f21": 199, "f22": 200, "f23": 201, "f24": 202,
}

passed = failed = 0


def keymap(variant, options):
    names = RuleNames(b"wierd", b"pc105", b"wierd,wierd", variant.encode(), options.encode())
    km = lib.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0)
    if not km:
        sys.exit(f"not ok - keymap wierd({variant}) with {options} failed to compile")
    return km


def typed(km, combo, ru=False):
    """Keysym name of the last key in combo ("f23+shift+r"), others held.
    "mods:ralt" instead names the real modifiers that holding ralt turns on."""
    if combo.startswith("mods:"):
        return mods(km, combo[5:])
    st = lib.xkb_state_new(km)
    if ru:  # grp:caps_toggle
        lib.xkb_state_update_key(st, KEY["caps"], 1)
        lib.xkb_state_update_key(st, KEY["caps"], 0)
    *held, key = combo.split("+")
    for h in held:
        lib.xkb_state_update_key(st, KEY[h], 1)
    sym = lib.xkb_state_key_get_one_sym(st, KEY[key])
    lib.xkb_state_unref(st)
    buf = ctypes.create_string_buffer(64)
    lib.xkb_keysym_get_name(sym, buf, 64)
    return buf.value.decode()


def mods(km, key):
    st = lib.xkb_state_new(km)
    lib.xkb_state_update_key(st, KEY[key], 1)
    active = [m for m in ("Shift", "Control", "Mod1", "Mod3", "Mod4", "Mod5")
              if lib.xkb_state_mod_name_is_active(st, m.encode(), 1) > 0]  # XKB_STATE_MODS_EFFECTIVE
    lib.xkb_state_unref(st)
    return "+".join(active)


def check(km, label, ru, cases):
    global passed, failed
    bad = [(c, typed(km, c, ru), w) for c, w in cases.items()]
    bad = [b for b in bad if b[1] != b[2]]
    passed += len(cases) - len(bad)
    failed += len(bad)
    for combo, got, want in bad:
        print(f"not ok - {label}: {combo} typed {got}, want {want}")
    if not bad:
        print(f"ok - {label}")


M3 = {
    "r": "braceleft", "t": "braceright", "y": "at", "u": "numbersign", "i": "colon",
    "o": "semicolon", "p": "asciicircum", "a": "equal", "d": "ampersand",
    "f": "bracketleft", "g": "bracketright", "h": "minus", "j": "quotedbl",
    "k": "apostrophe", "l": "asterisk", ";": "exclam", "'": "dollar",
    "z": "percent", "x": "less", "c": "greater", "v": "parenleft", "b": "parenright",
    "n": "underscore", "m": "plus", ",": "comma", ".": "period", "/": "question",
}
m3 = {f"f23+{k}": v for k, v in M3.items()}
m3_shift = {f"f23+shift+{k}": v for k, v in M3.items()}

seat = keymap("us,ru", "grp:caps_toggle,wierd:fkeys")
check(seat, "us: letters and Option characters unchanged", False,
      {"r": "r", "shift+r": "R", "ralt+r": "registered", "ralt+shift+r": "permille", "q": "q", "/": "slash"})
check(seat, "us: M3 symbols", False, m3)
check(seat, "us: M3 symbols with Shift", False, m3_shift)
check(seat, "us: M3 leaves unmapped keys alone", False, {"f23+q": "q", "f23+w": "w", "f23+s": "s", "f23+e": "e"})
check(seat, "F20-F24 are plain F-keys, F23 is M3", False,
      {"f20": "F20", "f21": "F21", "f22": "F22", "f23": "ISO_Level5_Shift", "f24": "F24", "shift+f23": "ISO_Level5_Shift"})
check(seat, "ru: letters unchanged, AltGr types the letter", True,
      {"r": "Cyrillic_ka", "shift+r": "Cyrillic_KA", "ralt+r": "Cyrillic_ka", "ralt+h": "U20BD", "o": "Cyrillic_shcha", "m": "Cyrillic_softsign"})
check(seat, "ru: M3 symbols", True, m3)
check(seat, "ru: M3 symbols with Shift", True, m3_shift)
check(seat, "ru: M3 ъ щ ё", True,
      {"f23+q": "Cyrillic_hardsign", "f23+shift+q": "Cyrillic_HARDSIGN", "f23+w": "Cyrillic_shcha", "f23+s": "Cyrillic_io", "f23+shift+s": "Cyrillic_IO"})
check(seat, "Shift+F12 is just Shift+F12 (leaderkey)", False, {"shift+f12": "F12"})
check(seat, "MacBook: § left of 1, right Alt is AltGr", False, {"`": "section", "shift+`": "plusminus", "ralt": "ISO_Level3_Shift", "mods:ralt": "Mod5"})

zmk = keymap("us_zmk,ru_zmk", "grp:caps_toggle,wierd:fkeys")
check(zmk, "zmk us: o, p, m unchanged", False, {"o": "o", "p": "p", "m": "m", "alt+m": "m"})
check(zmk, "zmk us: M3 symbols", False, m3)
check(zmk, "zmk: Shift+F12 is just Shift+F12 (leaderkey)", False, {"shift+f12": "F12"})
check(zmk, "zmk us: ` and ~ left of A", False, {"`": "grave", "shift+`": "asciitilde"})
check(zmk, "zmk ru: ` and ~ left of A", True, {"`": "grave", "shift+`": "asciitilde"})
check(zmk, "zmk: right Alt is Alt (for Hyper)", False, {"ralt": "Alt_L", "mods:ralt": "Mod1"})
check(zmk, "zmk ru: right Alt is Alt (for Hyper)", True, {"ralt": "Alt_L"})
check(zmk, "zmk ru: з and х one key left, Alt+M is Alt+ь", True,
      {"o": "Cyrillic_ze", "shift+o": "Cyrillic_ZE", "p": "Cyrillic_ha", "shift+p": "Cyrillic_HA",
       "m": "Cyrillic_softsign", "alt+m": "Cyrillic_softsign"})
check(zmk, "zmk ru: M3 symbols", True, m3)

print(f"# {passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
PY
