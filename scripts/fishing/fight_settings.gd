class_name FightSettings
extends Resource
## Ajustes compartilhados pela simulação e pela interface. Duplique o .tres para testar outro equilíbrio.

const FishProfile := preload("res://scripts/fishing/fish_fight_profile.gd")

@export_group("Controles")
## Simplifica a inclinação para esquerda/direita sem remover a movimentação do peixe.
@export var apenas_laterais := false
@export_range(0.05, 0.5, 0.01) var zona_morta := 0.20
@export_range(2.0, 20.0, 1.0, "degrees") var angulo_perfeito := 15.0
@export_range(23.0, 45.0, 1.0, "degrees") var angulo_correto := 30.0
@export_range(46.0, 85.0, 1.0, "degrees") var angulo_parcial := 60.0
## A menor margem para teclado é 22,5 graus para cobrir oito direções.
@export_range(0.0, 12.0, 0.5, "degrees") var ajuda_teclado := 5.0
@export_range(0.1, 0.8, 0.01, "suffix:s") var tolerancia_virada := 0.32
@export_range(0.12, 1.1, 0.01, "suffix:s") var aviso_antecipado := 0.52

@export_group("Câmera e direção")
## 100% desconta todo o deslocamento da câmera. Reduza para misturar o movimento aparente na tela.
@export_range(0., 100., 1., "suffix:%") var compensacao_camera := 100.
## Tempo de resposta da seta e do comando. Zero desliga o filtro.
@export_range(0., .25, .005, "suffix:s") var suavizacao_direcao := .055
## Erro máximo entre a direção filtrada e a medida. Uma inversão é sempre imediata.
@export_range(0., 20., .5, "degrees") var atraso_maximo := 8.
## Abaixo desta velocidade não se pede direção. Referência de 1080 px de altura.
@export_range(0., 60., 1., "suffix:px/s") var velocidade_minima_tela := 12.
## Aceita também o comando anterior durante um giro da câmera. Zero desliga a tolerância.
@export_range(0., .5, .01, "suffix:s") var tolerancia_camera := .20
## Mudança de ângulo causada só pela câmera para ativar a tolerância.
@export_range(5., 180., 5., "suffix:°/s") var giro_minimo_camera := 30.
## Ponto de enquadramento entre o pescador (0) e o peixe (1).
@export_range(0., 1., .01) var foco_peixe := .46
## Resposta do enquadramento automático durante o pico da arrancada. 100% mantém o ritmo normal.
@export_range(0., 100., 5., "suffix:%") var acompanhamento_arrancada := 45.
## Parcela do nado a preservar na tela. Limita o reenquadramento automático longe das bordas.
## Zero desliga o limite. O giro manual continua livre.
@export_range(0., 80., 5., "suffix:%") var nado_visivel := 40.

@export_group("Movimento")
@export_range(0.5, 1.8, 0.05) var ritmo := 1.0
@export_range(6.0, 65.0, 1.0, "suffix:m/s²") var aceleracao := 34.0
@export_range(4.0, 24.0, 0.5, "suffix:rad/s") var giro := 17.0
## Limite da mudança de direção dentro de uma manobra. As viradas anunciadas têm sua própria tolerância.
@export_range(75., 360., 5., "suffix:°/s") var curva := 175.
@export_range(0.0, 1.5, 0.05, "suffix:m/s") var linha_cedida := 0.46
@export_range(0.35, 2.0, 0.05) var recolhimento := 1.0
@export_range(0.55, 1.5, 0.05, "suffix:s") var duracao_salto := 0.92

@export_group("Tensão da linha")
## Abaixo deste limite começa a contagem de folga. Todos os limites são percentuais.
@export_range(1.0, 24.0, 1.0, "suffix:%") var folga := 15.0
@export_range(25.0, 48.0, 1.0, "suffix:%") var ideal_min := 35.0
@export_range(52.0, 75.0, 1.0, "suffix:%") var ideal_max := 65.0
@export_range(76.0, 96.0, 1.0, "suffix:%") var perigo := 85.0
@export_range(0.5, 4.0, 0.05, "suffix:s") var tempo_folga := 1.65
@export_range(5.0, 65.0, 1.0, "suffix:%/s") var alivio := 21.0
@export_range(4.0, 55.0, 1.0, "suffix:%/s") var tracao := 18.0
@export_range(6.0, 60.0, 1.0, "suffix:%/s") var pressao_recolher := 24.0
@export_range(8.0, 65.0, 1.0, "suffix:%/s") var perda_investida := 32.0

@export_group("Energia do peixe")
## Fração da reserva consumida por segundo com boa pressão.
@export_range(0.06, 0.65, 0.01) var desgaste := 0.26
@export_range(0.0, 0.4, 0.01) var custo_arrancada := 0.10
@export_range(0.0, 0.4, 0.01) var custo_salto := 0.10
@export_range(0.05, 0.6, 0.01) var recuperacao := 0.24
## Fração máxima recuperável durante uma pausa. A reserva cheia é exclusiva da fisgada.
@export_range(0.25, 0.95, 0.01) var teto_recuperacao := 0.68

@export_group("Interface")
@export var mostrar_indicador := true
@export var mostrar_previsao := true
@export_range(32, 78, 1, "suffix:px") var raio_indicador := 52
@export_range(0.0, 1.0, 0.05) var vibracao := 0.45

@export_group("Peixes")
@export var perfis: Array[FishProfile] = []

func perfil(id: StringName) -> FishProfile:
	for p in perfis:
		if p != null and p.especie == id:
			return p
	return FishProfile.new()

func qualidade(t: float) -> float:
	if t < ideal_min: return smoothstep(folga, ideal_min, t)
	return 1.0 - smoothstep(ideal_max, 100.0, t)

func margem(teclado: bool) -> float:
	return angulo_correto + (ajuda_teclado if teclado else 0.0)

## Retorna 1 para a manobra perfeita, 0 em neutro e um valor negativo para oposição.
func alinhamento(alvo: Vector2, entrada: Vector2, teclado: bool) -> float:
	if entrada.length() < zona_morta or alvo.is_zero_approx(): return 0.0
	var erro := absf(rad_to_deg(entrada.angle_to(alvo)))
	var extra := ajuda_teclado if teclado else 0.0
	if erro <= angulo_perfeito + extra: return 1.0
	if erro <= margem(teclado): return 0.84
	if erro <= angulo_parcial + extra: return 0.40
	return -smoothstep(angulo_parcial + extra, 160.0, erro)
