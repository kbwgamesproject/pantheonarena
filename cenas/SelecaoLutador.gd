extends Control

## Tela de Seleção de Lutadores (16 cards: 15 lutadores + Boss "pan" com "?" enquanto bloqueado).
## Possui contador regressivo visível de 60 segundos; ao zerar, confirma os lutadores sob os cursores.

const ARENA_SCENE := "res://cenas/cath_church.tscn"
const GRID_COLUMNS := 8
const SELECTION_DURATION := 60.0

@onready var mode_label: Label = $TopBar/ModeLabel
@onready var timer_label: Label = $TopBar/TimerLabel
@onready var cards_grid: GridContainer = $CenterGrid/CardsGrid
@onready var p1_preview_label: Label = $BottomBar/P1Box/P1Preview
@onready var p2_preview_label: Label = $BottomBar/P2Box/P2Preview

var p1_index: int = 0
var p2_index: int = 1
var p1_confirmed: bool = false
var p2_confirmed: bool = false
var time_left: float = SELECTION_DURATION

var _cards: Array[PanelContainer] = []
var _launched: bool = false


func _ready() -> void:
	var is_vs := (GameState.current_mode == GameState.GameMode.VS_MODE)
	mode_label.text = "VS MODE - SELECT FIGHTERS" if is_vs else "ARCADE MODE - SELECT FIGHTER"
	p2_confirmed = not is_vs
	time_left = SELECTION_DURATION

	_construir_cards()
	_atualizar_visual()


func _process(delta: float) -> void:
	if _launched:
		return

	time_left = maxf(0.0, time_left - delta)
	timer_label.text = "%02d" % ceili(time_left)

	if time_left <= 0.0:
		_confirmar_por_tempo()
		return

	if not p1_confirmed:
		_processar_cursor_jogador(1)
	if GameState.current_mode == GameState.GameMode.VS_MODE and not p2_confirmed:
		_processar_cursor_jogador(2)


func _processar_cursor_jogador(pid: int) -> void:
	var prefix := "p%d_" % pid
	var idx := p1_index if pid == 1 else p2_index
	var moved := false

	if Input.is_action_just_pressed(prefix + "right"):
		idx = posmod(idx + 1, GameState.ROSTER.size())
		moved = true
	elif Input.is_action_just_pressed(prefix + "left"):
		idx = posmod(idx - 1, GameState.ROSTER.size())
		moved = true
	elif Input.is_action_just_pressed(prefix + "down"):
		idx = posmod(idx + GRID_COLUMNS, GameState.ROSTER.size())
		moved = true
	elif Input.is_action_just_pressed(prefix + "up"):
		idx = posmod(idx - GRID_COLUMNS, GameState.ROSTER.size())
		moved = true

	if moved:
		if pid == 1:
			p1_index = idx
		else:
			p2_index = idx
		_atualizar_visual()

	var confirm := (
		Input.is_action_just_pressed(prefix + "start")
		or Input.is_action_just_pressed(prefix + "low_kick")
		or Input.is_action_just_pressed(prefix + "high_punch")
		or (pid == 1 and Input.is_action_just_pressed("ui_accept"))
	)
	if confirm:
		var chosen_id: String = GameState.ROSTER[idx]["id"]
		if GameState.is_fighter_selectable(chosen_id):
			if pid == 1:
				p1_confirmed = true
			else:
				p2_confirmed = true
			_atualizar_visual()
			_verificar_inicio_partida()


func _confirmar_por_tempo() -> void:
	if not p1_confirmed:
		var p1_id: String = GameState.ROSTER[p1_index]["id"]
		if not GameState.is_fighter_selectable(p1_id):
			p1_index = 0
		p1_confirmed = true

	if GameState.current_mode == GameState.GameMode.VS_MODE and not p2_confirmed:
		var p2_id: String = GameState.ROSTER[p2_index]["id"]
		if not GameState.is_fighter_selectable(p2_id):
			p2_index = 1
		p2_confirmed = true

	_atualizar_visual()
	_verificar_inicio_partida()


func _verificar_inicio_partida() -> void:
	if _launched:
		return
	if p1_confirmed and p2_confirmed:
		_launched = true
		var p1_id: String = GameState.ROSTER[p1_index]["id"]
		if GameState.current_mode == GameState.GameMode.ARCADE:
			GameState.start_arcade(p1_id)
		else:
			var p2_id: String = GameState.ROSTER[p2_index]["id"]
			GameState.start_vs_mode(p1_id, p2_id)
		get_tree().change_scene_to_file(ARENA_SCENE)


func _construir_cards() -> void:
	for child in cards_grid.get_children():
		child.queue_free()
	_cards.clear()

	for i in range(GameState.ROSTER.size()):
		var entry: Dictionary = GameState.ROSTER[i]
		var fid: String = entry["id"]
		var unlocked := GameState.is_fighter_selectable(fid)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(88, 108)

		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vbox)

		var portrait_path: String = entry["portrait"]
		if unlocked and ResourceLoader.exists(portrait_path):
			var tex_rect := TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(76, 72)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture = load(portrait_path) as Texture2D
			vbox.add_child(tex_rect)
		else:
			var badge := ColorRect.new()
			badge.custom_minimum_size = Vector2(76, 72)
			badge.color = entry["tint"] if unlocked else Color(0.12, 0.12, 0.15, 1.0)
			var q_lbl := Label.new()
			q_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if not unlocked:
				q_lbl.text = "?"
				q_lbl.add_theme_font_size_override("font_size", 36)
			else:
				q_lbl.text = "PM" if fid == "priest_muscle" else ("PAN" if fid == "pan" else fid.replace("lutador", "L"))
				q_lbl.add_theme_font_size_override("font_size", 22)
			badge.add_child(q_lbl)
			vbox.add_child(badge)

		var name_lbl := Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.text = entry["name"] if unlocked else "???"
		vbox.add_child(name_lbl)

		cards_grid.add_child(card)
		_cards.append(card)


func _atualizar_visual() -> void:
	var is_vs := (GameState.current_mode == GameState.GameMode.VS_MODE)
	for i in range(_cards.size()):
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.10, 0.10, 0.16, 0.95)
		style.set_border_width_all(3)

		var on_p1 := (i == p1_index)
		var on_p2 := is_vs and (i == p2_index)
		if on_p1 and on_p2:
			style.border_color = Color(1.0, 0.85, 0.2, 1.0)
		elif on_p1:
			style.border_color = Color(0.2, 0.9, 0.35, 1.0)
		elif on_p2:
			style.border_color = Color(0.95, 0.25, 0.25, 1.0)
		else:
			style.border_color = Color(0.32, 0.32, 0.42, 1.0)
			style.set_border_width_all(1)

		_cards[i].add_theme_stylebox_override("panel", style)

	var p1_entry: Dictionary = GameState.ROSTER[p1_index]
	var p1_name: String = p1_entry["name"] if GameState.is_fighter_selectable(p1_entry["id"]) else "??? (LOCKED)"
	p1_preview_label.text = "P1: %s [%s]" % [p1_name, "READY!" if p1_confirmed else "SELECTING"]

	if is_vs:
		var p2_entry: Dictionary = GameState.ROSTER[p2_index]
		var p2_name: String = p2_entry["name"] if GameState.is_fighter_selectable(p2_entry["id"]) else "??? (LOCKED)"
		p2_preview_label.text = "P2: %s [%s]" % [p2_name, "READY!" if p2_confirmed else "SELECTING"]
	else:
		p2_preview_label.text = "CPU LADDER: 15 OPPONENTS + PAN"
