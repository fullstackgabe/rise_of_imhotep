extends Node

## Atributos da partida. Os números (iniciais, bônus das cartas) ficam em `Balance`.

var selected_character := "rick"  # "rick" ou "evelyn"

var speed      := 200.0
var bullet_dmg := 1
var resistance := 0
var fire_rate  := 0.25  # segundos entre tiros (menor = mais rápido)
var regen_hp   := 5     # HP regenerado por ciclo
var regen_rate := 8.0   # segundos entre cada regeneração

func _ready() -> void:
	reset()

# Volta os atributos aos valores iniciais (chamado ao começar uma partida nova).
func reset() -> void:
	speed      = Balance.f("speed")
	bullet_dmg = Balance.i("bullet_dmg")
	resistance = Balance.i("resistance")
	fire_rate  = Balance.f("fire_rate")
	regen_hp   = Balance.i("regen_hp")
	regen_rate = Balance.f("regen_rate")

## Ganho automático a cada nível, além da carta escolhida (usuário 15/12). A vida máxima fica no HUD.
func auto_level_up() -> void:
	speed    += Balance.f("auto_speed")
	regen_hp += Balance.i("auto_regen")

## Bônus das cartas por faixa de nível (usuário 15/12: quanto maior o nível, mais atributo): 2-4, 5-8 e 9+.
const TIER_LEVELS := [5, 9]

## As cartas não têm limite de vezes (usuário 16/12).
func tier(level: int) -> int:
	return 0 if level < TIER_LEVELS[0] else (1 if level < TIER_LEVELS[1] else 2)

func upgrade_speed(level: int) -> void:
	speed += Balance.f("up_speed", tier(level))

func upgrade_force(level: int) -> void:
	bullet_dmg += Balance.i("up_force", tier(level))

func upgrade_resistance(level: int) -> void:
	resistance += Balance.i("up_res", tier(level))

func upgrade_fire_rate(level: int) -> void:
	fire_rate *= 1.0 - Balance.pct("up_fire", tier(level))

func upgrade_regen(level: int) -> void:
	regen_hp += Balance.i("up_regen", tier(level))
	regen_rate *= 1.0 - Balance.pct("up_regen_cut", tier(level))
