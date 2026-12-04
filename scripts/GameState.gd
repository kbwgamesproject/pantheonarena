extends Node

## Singleton global (Autoload) que gerencia o fluxo do jogo, catálogo dos 16 lutadores,
## progressão do modo Arcade e desbloqueio persistente do Boss (pan).

enum GameMode {
	ARCADE,
	VS_MODE,
}

const SAVE_PATH := "user://pantheon_save.cfg"
const BOSS_ID := "pan"

const ROSTER: Array[Dictionary] = [
	{"id": "priest_muscle", "name": "PRIEST MUSCLE", "scene": "res://cenas/priest_muscle.tscn", "portrait": "res://sprites/portraits/priest_muscle.png", "is_boss": false, "tint": Color(1.0, 1.0, 1.0)},
	{"id": "lutador2",      "name": "LUTADOR 2",     "scene": "res://cenas/lutadores/lutador2.tscn", "portrait": "res://sprites/portraits/lutador2.png", "is_boss": false, "tint": Color(0.95, 0.45, 0.45)},
	{"id": "lutador3",      "name": "LUTADOR 3",     "scene": "res://cenas/lutadores/lutador3.tscn", "portrait": "res://sprites/portraits/lutador3.png", "is_boss": false, "tint": Color(0.45, 0.85, 0.55)},
	{"id": "lutador4",      "name": "LUTADOR 4",     "scene": "res://cenas/lutadores/lutador4.tscn", "portrait": "res://sprites/portraits/lutador4.png", "is_boss": false, "tint": Color(0.45, 0.65, 0.98)},
	{"id": "lutador5",      "name": "LUTADOR 5",     "scene": "res://cenas/lutadores/lutador5.tscn", "portrait": "res://sprites/portraits/lutador5.png", "is_boss": false, "tint": Color(0.95, 0.80, 0.35)},
	{"id": "lutador6",      "name": "LUTADOR 6",     "scene": "res://cenas/lutadores/lutador6.tscn", "portrait": "res://sprites/portraits/lutador6.png", "is_boss": false, "tint": Color(0.85, 0.45, 0.90)},
	{"id": "lutador7",      "name": "LUTADOR 7",     "scene": "res://cenas/lutadores/lutador7.tscn", "portrait": "res://sprites/portraits/lutador7.png", "is_boss": false, "tint": Color(0.35, 0.88, 0.88)},
	{"id": "lutador8",      "name": "LUTADOR 8",     "scene": "res://cenas/lutadores/lutador8.tscn", "portrait": "res://sprites/portraits/lutador8.png", "is_boss": false, "tint": Color(0.95, 0.60, 0.30)},
	{"id": "lutador9",      "name": "LUTADOR 9",     "scene": "res://cenas/lutadores/lutador9.tscn", "portrait": "res://sprites/portraits/lutador9.png", "is_boss": false, "tint": Color(0.65, 0.90, 0.40)},
	{"id": "lutador10",     "name": "LUTADOR 10",    "scene": "res://cenas/lutadores/lutador10.tscn", "portrait": "res://sprites/portraits/lutador10.png", "is_boss": false, "tint": Color(0.60, 0.50, 0.95)},
	{"id": "lutador11",     "name": "LUTADOR 11",    "scene": "res://cenas/lutadores/lutador11.tscn", "portrait": "res://sprites/portraits/lutador11.png", "is_boss": false, "tint": Color(0.95, 0.50, 0.70)},
	{"id": "lutador12",     "name": "LUTADOR 12",    "scene": "res://cenas/lutadores/lutador12.tscn", "portrait": "res://sprites/portraits/lutador12.png", "is_boss": false, "tint": Color(0.50, 0.75, 0.70)},
	{"id": "lutador13",     "name": "LUTADOR 13",    "scene": "res://cenas/lutadores/lutador13.tscn", "portrait": "res://sprites/portraits/lutador13.png", "is_boss": false, "tint": Color(0.85, 0.70, 0.50)},
	{"id": "lutador14",     "name": "LUTADOR 14",    "scene": "res://cenas/lutadores/lutador14.tscn", "portrait": "res://sprites/portraits/lutador14.png", "is_boss": false, "tint": Color(0.75, 0.85, 0.95)},
	{"id": "lutador15",     "name": "LUTADOR 15",    "scene": "res://cenas/lutadores/lutador15.tscn", "portrait": "res://sprites/portraits/lutador15.png", "is_boss": false, "tint": Color(0.70, 0.45, 0.45)},
	{"id": "pan",           "name": "PAN",           "scene": "res://cenas/lutadores/pan.tscn",       "portrait": "res://sprites/portraits/pan.png",       "is_boss": true,  "tint": Color(0.95, 0.20, 0.25)},
]

var current_mode: GameMode = GameMode.ARCADE
var match_started_from_menu: bool = false
var p1_fighter_id: String = "priest_muscle"
var p2_fighter_id: String = "lutador2"
var boss_unlocked: bool = false

var arcade_ladder: Array[String] = []
var arcade_stage_index: int = 0


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		boss_unlocked = bool(cfg.get_value("progress", "boss_unlocked", false))


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "boss_unlocked", boss_unlocked)
	cfg.save(SAVE_PATH)


func unlock_boss() -> void:
	if not boss_unlocked:
		boss_unlocked = true
		save_progress()


func get_fighter_info(fighter_id: String) -> Dictionary:
	for entry in ROSTER:
		if entry["id"] == fighter_id:
			return entry
	return ROSTER[0]


func is_fighter_selectable(fighter_id: String) -> bool:
	var info := get_fighter_info(fighter_id)
	if bool(info.get("is_boss", false)):
		return boss_unlocked
	return true


func start_arcade(chosen_p1_id: String) -> void:
	current_mode = GameMode.ARCADE
	match_started_from_menu = true
	p1_fighter_id = chosen_p1_id if is_fighter_selectable(chosen_p1_id) else "priest_muscle"
	arcade_ladder.clear()

	# Todos os oponentes não-boss em sequência, seguidos pelo Boss ("pan")
	for entry in ROSTER:
		var fid: String = entry["id"]
		if bool(entry.get("is_boss", false)):
			continue
		if fid == p1_fighter_id:
			continue
		arcade_ladder.append(fid)
	arcade_ladder.append(BOSS_ID)

	arcade_stage_index = 0
	p2_fighter_id = arcade_ladder[0]


func start_vs_mode(chosen_p1_id: String, chosen_p2_id: String) -> void:
	current_mode = GameMode.VS_MODE
	match_started_from_menu = true
	p1_fighter_id = chosen_p1_id if is_fighter_selectable(chosen_p1_id) else "priest_muscle"
	p2_fighter_id = chosen_p2_id if is_fighter_selectable(chosen_p2_id) else "lutador2"
	arcade_ladder.clear()
	arcade_stage_index = 0


func is_arcade_boss_stage() -> bool:
	return current_mode == GameMode.ARCADE and p2_fighter_id == BOSS_ID


## Avança o Arcade para a próxima luta. Retorna true se ainda houver próximo oponente,
## ou false se o jogador venceu o Boss e finalizou o Arcade.
func advance_arcade() -> bool:
	if current_mode != GameMode.ARCADE:
		return false
	arcade_stage_index += 1
	if arcade_stage_index >= arcade_ladder.size():
		unlock_boss()
		return false
	p2_fighter_id = arcade_ladder[arcade_stage_index]
	return true
