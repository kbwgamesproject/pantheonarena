extends Node

## Singleton global (Autoload) que gerencia o fluxo do jogo, catálogo dos 16 lutadores,
## progressão do modo Arcade e desbloqueio persistente do Boss (pan).

enum GameMode {
	ARCADE,
	VS_MODE,
}

const SAVE_PATH := "user://pantheon_save.cfg"
const BOSS_ID := "pan"
const MAX_ARCADE_CONTINUES := 3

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

const ARENAS: Array[Dictionary] = [
	{"id": "priest_muscle_arena", "name": "PRIEST MUSCLE ARENA", "fighter_id": "priest_muscle", "bg": "res://sprites/arenas/priest_muscle_arena.png", "is_boss": false},
	{"id": "jogador2_arena",      "name": "JOGADOR 2 ARENA",     "fighter_id": "lutador2",      "bg": "res://sprites/arenas/jogador2_arena.png",      "is_boss": false},
	{"id": "jogador3_arena",      "name": "JOGADOR 3 ARENA",     "fighter_id": "lutador3",      "bg": "res://sprites/arenas/jogador3_arena.png",      "is_boss": false},
	{"id": "jogador4_arena",      "name": "JOGADOR 4 ARENA",     "fighter_id": "lutador4",      "bg": "res://sprites/arenas/jogador4_arena.png",      "is_boss": false},
	{"id": "jogador5_arena",      "name": "JOGADOR 5 ARENA",     "fighter_id": "lutador5",      "bg": "res://sprites/arenas/jogador5_arena.png",      "is_boss": false},
	{"id": "jogador6_arena",      "name": "JOGADOR 6 ARENA",     "fighter_id": "lutador6",      "bg": "res://sprites/arenas/jogador6_arena.png",      "is_boss": false},
	{"id": "jogador7_arena",      "name": "JOGADOR 7 ARENA",     "fighter_id": "lutador7",      "bg": "res://sprites/arenas/jogador7_arena.png",      "is_boss": false},
	{"id": "jogador8_arena",      "name": "JOGADOR 8 ARENA",     "fighter_id": "lutador8",      "bg": "res://sprites/arenas/jogador8_arena.png",      "is_boss": false},
	{"id": "jogador9_arena",      "name": "JOGADOR 9 ARENA",     "fighter_id": "lutador9",      "bg": "res://sprites/arenas/jogador9_arena.png",      "is_boss": false},
	{"id": "jogador10_arena",     "name": "JOGADOR 10 ARENA",    "fighter_id": "lutador10",     "bg": "res://sprites/arenas/jogador10_arena.png",     "is_boss": false},
	{"id": "jogador11_arena",     "name": "JOGADOR 11 ARENA",    "fighter_id": "lutador11",     "bg": "res://sprites/arenas/jogador11_arena.png",     "is_boss": false},
	{"id": "jogador12_arena",     "name": "JOGADOR 12 ARENA",    "fighter_id": "lutador12",     "bg": "res://sprites/arenas/jogador12_arena.png",     "is_boss": false},
	{"id": "jogador13_arena",     "name": "JOGADOR 13 ARENA",    "fighter_id": "lutador13",     "bg": "res://sprites/arenas/jogador13_arena.png",     "is_boss": false},
	{"id": "jogador14_arena",     "name": "JOGADOR 14 ARENA",    "fighter_id": "lutador14",     "bg": "res://sprites/arenas/jogador14_arena.png",     "is_boss": false},
	{"id": "jogador15_arena",     "name": "JOGADOR 15 ARENA",    "fighter_id": "lutador15",     "bg": "res://sprites/arenas/jogador15_arena.png",     "is_boss": false},
	{"id": "pan_arena",           "name": "PAN ARENA",           "fighter_id": "pan",           "bg": "res://sprites/arenas/pan_arena.png",           "is_boss": true},
]

var current_mode: GameMode = GameMode.ARCADE
var match_started_from_menu: bool = false
var skip_title_press_start: bool = false
var p1_fighter_id: String = "priest_muscle"
var p2_fighter_id: String = "lutador2"
var selected_arena_id: String = "priest_muscle_arena"
var last_winner_player_id: int = 1
var last_winner_fighter_id: String = "priest_muscle"
var boss_unlocked: bool = false

var arcade_ladder: Array[String] = []
var arcade_stage_index: int = 0
var arcade_continues: int = MAX_ARCADE_CONTINUES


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


func get_vs_portrait_path(fighter_id: String) -> String:
	return "res://sprites/vs/%s_vs.png" % fighter_id


func get_victory_portrait_path(fighter_id: String) -> String:
	return "res://sprites/victory/%s_victory.png" % fighter_id


func get_defeat_portrait_path(fighter_id: String) -> String:
	return "res://sprites/defeat/%s_defeat.png" % fighter_id


## Padrão PlayStation nos menus: Avançar = Start ou Bola (high_kick)
static func is_advance_just_pressed(pid: int = 0) -> bool:
	if pid == 0:
		return is_advance_just_pressed(1) or is_advance_just_pressed(2)
	var prefix := "p%d_" % pid
	return Input.is_action_just_pressed(prefix + "start") or Input.is_action_just_pressed(prefix + "high_kick")


## Padrão PlayStation nos menus: Voltar = Select ou X (low_kick)
static func is_back_just_pressed(pid: int = 0) -> bool:
	if pid == 0:
		return is_back_just_pressed(1) or is_back_just_pressed(2)
	var prefix := "p%d_" % pid
	return Input.is_action_just_pressed(prefix + "select") or Input.is_action_just_pressed(prefix + "low_kick")


func is_fighter_selectable(fighter_id: String) -> bool:
	var info := get_fighter_info(fighter_id)
	if bool(info.get("is_boss", false)):
		return boss_unlocked
	return true


func get_arena_info(arena_id: String) -> Dictionary:
	for entry in ARENAS:
		if entry["id"] == arena_id:
			return entry
	return ARENAS[0]


func get_arena_for_fighter(fighter_id: String) -> String:
	for entry in ARENAS:
		if entry["fighter_id"] == fighter_id:
			return entry["id"]
	return ARENAS[0]["id"]


func is_arena_selectable(arena_id: String) -> bool:
	var info := get_arena_info(arena_id)
	if bool(info.get("is_boss", false)):
		return boss_unlocked
	return true


func get_selectable_arenas() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in ARENAS:
		if not bool(entry.get("is_boss", false)) or boss_unlocked:
			result.append(entry)
	return result


func start_arcade(chosen_p1_id: String) -> void:
	current_mode = GameMode.ARCADE
	match_started_from_menu = true
	p1_fighter_id = chosen_p1_id if is_fighter_selectable(chosen_p1_id) else "priest_muscle"
	arcade_continues = MAX_ARCADE_CONTINUES
	arcade_ladder.clear()

	# Todos os oponentes não-boss em sequência aleatória, seguidos pelo Boss ("pan")
	for entry in ROSTER:
		var fid: String = entry["id"]
		if bool(entry.get("is_boss", false)):
			continue
		if fid == p1_fighter_id:
			continue
		arcade_ladder.append(fid)
	arcade_ladder.shuffle()
	arcade_ladder.append(BOSS_ID)

	arcade_stage_index = 0
	p2_fighter_id = arcade_ladder[0]
	# No Arcade, o jogador enfrenta o adversário na arena do próprio adversário
	selected_arena_id = get_arena_for_fighter(p2_fighter_id)


func use_arcade_continue() -> bool:
	if arcade_continues <= 0:
		return false
	arcade_continues -= 1
	return true


func start_vs_mode(chosen_p1_id: String, chosen_p2_id: String, chosen_arena_id: String = "priest_muscle_arena") -> void:
	current_mode = GameMode.VS_MODE
	match_started_from_menu = true
	p1_fighter_id = chosen_p1_id if is_fighter_selectable(chosen_p1_id) else "priest_muscle"
	p2_fighter_id = chosen_p2_id if is_fighter_selectable(chosen_p2_id) else "lutador2"
	selected_arena_id = chosen_arena_id if is_arena_selectable(chosen_arena_id) else "priest_muscle_arena"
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
	selected_arena_id = get_arena_for_fighter(p2_fighter_id)
	return true
