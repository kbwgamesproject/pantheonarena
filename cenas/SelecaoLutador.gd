extends Control

## Tela de Seleção de Lutadores (16 cards: 15 lutadores + Boss "pan" com "?" enquanto bloqueado).
## Possui contador regressivo visível de 60 segundos; ao zerar, confirma os lutadores sob os cursores.

const ARENA_SCENE := "res://cenas/vs_screen.tscn"
const TITLE_SCENE := "res://cenas/title_screen.tscn"
const SELECAO_BG_PATH := "res://sprites/ui/selecao_bg.png"
const LOCKED_PORTRAIT_PATH := "res://sprites/portraits/pan_locked.png"
const GRID_COLUMNS := 8
const SELECTION_DURATION := 60.0
const CARD_SIZE := Vector2(68, 96)
const IDLE_FRAMES := 6
const IDLE_FPS := 8.0

@onready var background_image: TextureRect = $BackgroundImage
@onready var center_grid: CenterContainer = $CenterGrid
@onready var timer_label: Label = $TimerLabel
@onready var cards_grid: GridContainer = $CenterGrid/CardsGrid
@onready var arena_select_box: VBoxContainer = $ArenaSelectBox
@onready var arena_sample: TextureRect = $ArenaSelectBox/ArenaSampleFrame/ArenaSample
@onready var arena_name_label: Label = $ArenaSelectBox/ArenaNameLabel
@onready var p1_idle_sprite: Sprite2D = $P1IdleSprite
@onready var p2_idle_sprite: Sprite2D = $P2IdleSprite
@onready var p1_preview_label: Label = $P1Preview
@onready var p2_preview_label: Label = $P2Preview

enum Phase {
	SELECT_FIGHTERS,
	SELECT_ARENA,
}

var current_phase: Phase = Phase.SELECT_FIGHTERS
var p1_index: int = 0
var p2_index: int = 1
var arena_index: int = 0
var p1_confirmed: bool = false
var p2_confirmed: bool = false
var time_left: float = SELECTION_DURATION

var _cards: Array[PanelContainer] = []
var _selectable_arenas: Array[Dictionary] = []
var _launched: bool = false
var _p1_idle_timer: float = 0.0
var _p2_idle_timer: float = 0.0
var _p1_loaded_id: String = ""
var _p2_loaded_id: String = ""


func _ready() -> void:
	background_image.texture = _carregar_textura(SELECAO_BG_PATH)
	var is_vs := (GameState.current_mode == GameState.GameMode.VS_MODE)
	current_phase = Phase.SELECT_FIGHTERS
	p2_confirmed = not is_vs
	p2_idle_sprite.visible = is_vs
	p2_preview_label.visible = is_vs
	center_grid.visible = true
	arena_select_box.visible = false
	time_left = SELECTION_DURATION
	_selectable_arenas = GameState.get_selectable_arenas()

	_construir_cards()
	_atualizar_visual()


func _process(delta: float) -> void:
	_atualizar_animacao_idle(delta)

	if _launched:
		return

	time_left = maxf(0.0, time_left - delta)
	timer_label.text = "%02d" % ceili(time_left)

	if time_left <= 0.0:
		_confirmar_por_tempo()
		return

	if current_phase == Phase.SELECT_ARENA:
		_processar_selecao_arena()
		return

	if GameState.current_mode == GameState.GameMode.ARCADE:
		if not p1_confirmed:
			_processar_cursor_jogador(1)
	else:
		_processar_cursor_jogador(1)
		_processar_cursor_jogador(2)


func _atualizar_animacao_idle(delta: float) -> void:
	var frame_duration := 1.0 / IDLE_FPS

	if p1_idle_sprite.visible:
		_p1_idle_timer += delta
		if _p1_idle_timer >= frame_duration:
			_p1_idle_timer -= frame_duration
			p1_idle_sprite.frame = posmod(p1_idle_sprite.frame + 1, IDLE_FRAMES)

	if p2_idle_sprite.visible:
		_p2_idle_timer += delta
		if _p2_idle_timer >= frame_duration:
			_p2_idle_timer -= frame_duration
			p2_idle_sprite.frame = posmod(p2_idle_sprite.frame + 1, IDLE_FRAMES)


func _processar_cursor_jogador(pid: int) -> void:
	var is_confirmed := p1_confirmed if pid == 1 else p2_confirmed
	if is_confirmed:
		if GameState.is_back_just_pressed(pid):
			if pid == 1:
				p1_confirmed = false
			else:
				p2_confirmed = false
			_atualizar_visual()
		return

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

	if GameState.is_back_just_pressed(pid):
		_voltar_para_title()
		return

	if GameState.is_advance_just_pressed(pid):
		var chosen_id: String = GameState.ROSTER[idx]["id"]
		if GameState.is_fighter_selectable(chosen_id):
			if pid == 1:
				p1_confirmed = true
			else:
				p2_confirmed = true
			_atualizar_visual()
			_verificar_inicio_partida()


func _voltar_para_title() -> void:
	if _launched:
		return
	_launched = true
	GameState.skip_title_press_start = true
	get_tree().change_scene_to_file(TITLE_SCENE)


func _confirmar_por_tempo() -> void:
	if current_phase == Phase.SELECT_ARENA:
		_iniciar_partida_com_arena()
		return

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
	if GameState.current_mode == GameState.GameMode.VS_MODE:
		_iniciar_partida_com_arena()
	else:
		_verificar_inicio_partida()


func _verificar_inicio_partida() -> void:
	if _launched:
		return
	if p1_confirmed and p2_confirmed:
		if GameState.current_mode == GameState.GameMode.ARCADE:
			_launched = true
			var p1_id: String = GameState.ROSTER[p1_index]["id"]
			GameState.start_arcade(p1_id)
			get_tree().change_scene_to_file(ARENA_SCENE)
		else:
			_entrar_selecao_arena()


func _entrar_selecao_arena() -> void:
	current_phase = Phase.SELECT_ARENA
	center_grid.visible = false
	arena_select_box.visible = true
	arena_index = 0
	time_left = SELECTION_DURATION
	_atualizar_visual_arena()


func _processar_selecao_arena() -> void:
	if _selectable_arenas.is_empty():
		return

	if GameState.is_back_just_pressed(0):
		_voltar_selecao_lutadores()
		return

	var moved := false
	if Input.is_action_just_pressed("p1_right") or Input.is_action_just_pressed("p2_right"):
		arena_index = posmod(arena_index + 1, _selectable_arenas.size())
		moved = true
	elif Input.is_action_just_pressed("p1_left") or Input.is_action_just_pressed("p2_left"):
		arena_index = posmod(arena_index - 1, _selectable_arenas.size())
		moved = true

	if moved:
		_atualizar_visual_arena()

	if GameState.is_advance_just_pressed(0):
		_iniciar_partida_com_arena()


func _voltar_selecao_lutadores() -> void:
	current_phase = Phase.SELECT_FIGHTERS
	p1_confirmed = false
	p2_confirmed = false
	arena_select_box.visible = false
	center_grid.visible = true
	time_left = SELECTION_DURATION
	_atualizar_visual()


func _atualizar_visual_arena() -> void:
	if _selectable_arenas.is_empty():
		return
	var arena_info: Dictionary = _selectable_arenas[arena_index]
	arena_name_label.text = "< %s >" % arena_info["name"]

	var full_tex := _carregar_textura(arena_info["bg"])
	if full_tex != null:
		var w := float(full_tex.get_width())
		var h := float(full_tex.get_height())
		var crop_w := minf(w, 854.0)
		var crop_x := (w - crop_w) * 0.5
		var atlas := AtlasTexture.new()
		atlas.atlas = full_tex
		atlas.region = Rect2(crop_x, 0.0, crop_w, h)
		arena_sample.texture = atlas
	else:
		arena_sample.texture = null


func _iniciar_partida_com_arena() -> void:
	if _launched:
		return
	_launched = true
	var p1_id: String = GameState.ROSTER[p1_index]["id"]
	var p2_id: String = GameState.ROSTER[p2_index]["id"]
	var arena_id: String = _selectable_arenas[arena_index]["id"] if not _selectable_arenas.is_empty() else "priest_muscle_arena"
	GameState.start_vs_mode(p1_id, p2_id, arena_id)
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
		card.custom_minimum_size = CARD_SIZE
		card.clip_contents = true

		var portrait_path: String = entry["portrait"] if unlocked else LOCKED_PORTRAIT_PATH
		var tex := _carregar_textura(portrait_path)

		if tex != null:
			var tex_rect := TextureRect.new()
			tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tex_rect.texture = tex
			card.add_child(tex_rect)
		else:
			var badge := ColorRect.new()
			badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			badge.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
			card.add_child(badge)

		cards_grid.add_child(card)
		_cards.append(card)


func _carregar_textura(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


func _atualizar_idle_preview(pid: int, fighter_id: String, unlocked: bool) -> void:
	var sprite := p1_idle_sprite if pid == 1 else p2_idle_sprite
	if pid == 2 and GameState.current_mode != GameState.GameMode.VS_MODE:
		sprite.visible = false
		return

	if not unlocked:
		sprite.visible = false
		return

	var loaded_id := _p1_loaded_id if pid == 1 else _p2_loaded_id
	if loaded_id != fighter_id:
		var idle_path := "res://sprites/%s/idle.png" % fighter_id
		var tex := _carregar_textura(idle_path)
		if tex != null:
			sprite.texture = tex
			sprite.hframes = IDLE_FRAMES
			sprite.vframes = 1
			sprite.frame = 0
			if pid == 1:
				_p1_idle_timer = 0.0
				_p1_loaded_id = fighter_id
			else:
				_p2_idle_timer = 0.0
				_p2_loaded_id = fighter_id
		else:
			sprite.visible = false
			return

	sprite.visible = true


func _atualizar_visual() -> void:
	var is_vs := (GameState.current_mode == GameState.GameMode.VS_MODE)
	for i in range(_cards.size()):
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.10, 0.10, 0.16, 0.95)
		style.set_content_margin_all(3)

		var on_p1 := (i == p1_index)
		var on_p2 := is_vs and (i == p2_index)
		if on_p1 and on_p2:
			style.border_color = Color(1.0, 0.85, 0.2, 1.0)
			style.set_border_width_all(3)
		elif on_p1:
			style.border_color = Color(0.2, 0.9, 0.35, 1.0)
			style.set_border_width_all(3)
		elif on_p2:
			style.border_color = Color(0.95, 0.25, 0.25, 1.0)
			style.set_border_width_all(3)
		else:
			style.border_color = Color(0.32, 0.32, 0.42, 1.0)
			style.set_border_width_all(1)

		_cards[i].add_theme_stylebox_override("panel", style)

	var p1_entry: Dictionary = GameState.ROSTER[p1_index]
	var p1_id: String = p1_entry["id"]
	var p1_unlocked := GameState.is_fighter_selectable(p1_id)
	var p1_name: String = p1_entry["name"] if p1_unlocked else "??? (LOCKED)"
	p1_preview_label.text = "P1: %s [%s]" % [p1_name, "READY!" if p1_confirmed else "SELECTING"]
	_atualizar_idle_preview(1, p1_id, p1_unlocked)

	p2_preview_label.visible = is_vs
	if is_vs:
		var p2_entry: Dictionary = GameState.ROSTER[p2_index]
		var p2_id: String = p2_entry["id"]
		var p2_unlocked := GameState.is_fighter_selectable(p2_id)
		var p2_name: String = p2_entry["name"] if p2_unlocked else "??? (LOCKED)"
		p2_preview_label.text = "P2: %s [%s]" % [p2_name, "READY!" if p2_confirmed else "SELECTING"]
		_atualizar_idle_preview(2, p2_id, p2_unlocked)
	else:
		p2_idle_sprite.visible = false
