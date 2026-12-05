class_name HudCombate
extends CanvasLayer

## HUD básico de combate para Pantheon Arena:
## exibe barras de vida de P1/P2, timer do round e mensagens centrais (FIGHT, K.O., vencedor).

@onready var p1_name_label: Label = $Root/TopBar/P1Panel/P1Name
@onready var p1_health_bar: ProgressBar = $Root/TopBar/P1Panel/P1HealthBar
@onready var p1_rounds_label: Label = $Root/TopBar/P1Panel/P1Rounds
@onready var p2_name_label: Label = $Root/TopBar/P2Panel/P2Name
@onready var p2_health_bar: ProgressBar = $Root/TopBar/P2Panel/P2HealthBar
@onready var p2_rounds_label: Label = $Root/TopBar/P2Panel/P2Rounds
@onready var timer_label: Label = $Root/TopBar/TimerPanel/TimerLabel
@onready var round_label: Label = $Root/TopBar/TimerPanel/RoundLabel
@onready var center_banner: Label = $Root/CenterBanner


func _ready() -> void:
	_aplicar_estilo_barras()
	esconder_banner()


func configurar_lutadores(p1: LutadorBase, p2: LutadorBase, nome_p1: String = "PLAYER 1", nome_p2: String = "PLAYER 2") -> void:
	if p1_name_label:
		p1_name_label.text = nome_p1
	if p2_name_label:
		p2_name_label.text = nome_p2

	if is_instance_valid(p1):
		atualizar_vida(1, p1.current_health, p1.max_health)
		if not p1.health_changed.is_connected(_on_p1_health_changed):
			p1.health_changed.connect(_on_p1_health_changed)

	if is_instance_valid(p2):
		atualizar_vida(2, p2.current_health, p2.max_health)
		if not p2.health_changed.is_connected(_on_p2_health_changed):
			p2.health_changed.connect(_on_p2_health_changed)


func atualizar_vida(player_id: int, current: float, maximum: float) -> void:
	var bar := p1_health_bar if player_id == 1 else p2_health_bar
	if bar == null:
		return
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)


func atualizar_timer(seconds_left: float) -> void:
	if timer_label:
		timer_label.text = "%02d" % maxi(0, ceili(seconds_left))


func atualizar_rounds(round_num: int, p1_wins: int, p2_wins: int, rounds_to_win: int = 2) -> void:
	if round_label:
		round_label.text = "ROUND %d" % round_num
	if p1_rounds_label:
		p1_rounds_label.text = _formatar_bolinhas(p1_wins, rounds_to_win)
	if p2_rounds_label:
		p2_rounds_label.text = _formatar_bolinhas(p2_wins, rounds_to_win)


func _formatar_bolinhas(wins: int, total: int) -> String:
	var parts: Array[String] = []
	for i in range(total):
		parts.append("●" if i < wins else "○")
	return " ".join(parts)


func mostrar_banner(texto: String) -> void:
	if center_banner:
		center_banner.text = texto
		center_banner.visible = true


func esconder_banner() -> void:
	if center_banner:
		center_banner.visible = false


func _on_p1_health_changed(current: float, maximum: float) -> void:
	atualizar_vida(1, current, maximum)


func _on_p2_health_changed(current: float, maximum: float) -> void:
	atualizar_vida(2, current, maximum)


func _aplicar_estilo_barras() -> void:
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.12, 0.12, 0.16, 0.9)
	bg_style.border_width_left = 2
	bg_style.border_width_top = 2
	bg_style.border_width_right = 2
	bg_style.border_width_bottom = 2
	bg_style.border_color = Color(0.85, 0.78, 0.45, 1.0)

	var p1_fill := StyleBoxFlat.new()
	p1_fill.bg_color = Color(0.18, 0.78, 0.34, 1.0)
	p1_fill.border_width_left = 2
	p1_fill.border_width_top = 2
	p1_fill.border_width_bottom = 2
	p1_fill.border_color = Color(0, 0, 0, 0)

	var p2_fill := StyleBoxFlat.new()
	p2_fill.bg_color = Color(0.85, 0.24, 0.24, 1.0)
	p2_fill.border_width_top = 2
	p2_fill.border_width_right = 2
	p2_fill.border_width_bottom = 2
	p2_fill.border_color = Color(0, 0, 0, 0)

	if p1_health_bar:
		p1_health_bar.add_theme_stylebox_override("background", bg_style)
		p1_health_bar.add_theme_stylebox_override("fill", p1_fill)

	if p2_health_bar:
		p2_health_bar.add_theme_stylebox_override("background", bg_style.duplicate())
		p2_health_bar.add_theme_stylebox_override("fill", p2_fill)
