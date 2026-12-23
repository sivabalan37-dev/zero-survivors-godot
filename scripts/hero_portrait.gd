extends Control
class_name ZeroSurvivorsHeroPortrait

const PALETTES := {
    "kael_vanguard": [Color("#d8e3e8"), Color("#e0a52e"), Color("#263744")],
    "mira_tide": [Color("#67c9d5"), Color("#eaf7f5"), Color("#17647b")],
    "ren_sol": [Color("#f1bb42"), Color("#fff0bd"), Color("#9b4b26")],
    "aya_kestrel": [Color("#bb7bdb"), Color("#f0d8ff"), Color("#39264f")],
    "taro_ember": [Color("#d75a39"), Color("#ffcb69"), Color("#522b27")],
    "sena_void": [Color("#555b85"), Color("#9fa7d5"), Color("#171b35")],
    "dax_storm": [Color("#377fbd"), Color("#9de5ff"), Color("#172d49")],
    "niko_arc": [Color("#41b6a2"), Color("#b9fff0"), Color("#1c514e")],
    "elara_wisp": [Color("#a98ce0"), Color("#f4e9ff"), Color("#45356e")],
    "orion_crest": [Color("#b8a36b"), Color("#f3df9a"), Color("#3d3a32")],
    "lyra_frost": [Color("#a9d9f4"), Color("#f3fbff"), Color("#416b91")],
    "kairo_nova": [Color("#ed7a48"), Color("#ffe0a0"), Color("#713c34")],
    "vesper_quill": [Color("#658a9b"), Color("#c5e7ed"), Color("#253d4d")],
    "bram_iron": [Color("#747f89"), Color("#d5dbe0"), Color("#313b46")],
    "zuri_flash": [Color("#d9bf4e"), Color("#fff4a8"), Color("#655020")],
    "noa_harmony": [Color("#df8aa8"), Color("#ffe4ed"), Color("#663c56")],
    "silas_echo": [Color("#4c9a8a"), Color("#bce7d8"), Color("#24443e")],
    "rhea_comet": [Color("#dc725c"), Color("#ffe0b2"), Color("#63364b")]
}

var character_id := "kael_vanguard"

func set_character(hero_id: String) -> void:
    character_id = hero_id
    queue_redraw()

func _draw() -> void:
    var palette: Array = PALETTES.get(character_id, PALETTES["kael_vanguard"])
    var panel := Rect2(Vector2.ZERO, size)
    draw_rect(panel, Color("#101c29"), true)
    draw_rect(panel, palette[0], false, 2.0)
    var center := Vector2(size.x * 0.5, size.y * 0.38)
    draw_circle(center + Vector2(0, 2), minf(size.x, size.y) * 0.25, palette[2])
    draw_circle(center, minf(size.x, size.y) * 0.20, palette[1])
    draw_rect(Rect2(Vector2(size.x * 0.22, size.y * 0.61), Vector2(size.x * 0.56, size.y * 0.30)), palette[0], true)
    draw_rect(Rect2(Vector2(size.x * 0.40, size.y * 0.34), Vector2(size.x * 0.20, size.y * 0.08)), Color("#e8f6fa"), true)
    draw_line(Vector2(4, size.y - 4), Vector2(size.x - 4, size.y - 4), palette[1], 2.0)
