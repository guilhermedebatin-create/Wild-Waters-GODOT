class_name FishingPoseProfile
extends Resource
## Ajustes visuais compartilhados pelo controlador e pelo modelo. Não guarda estado da partida.

@export_group("Transições")
@export_range(0.0, 0.5, 0.01, "suffix:s") var mistura_clipes := 0.14
@export_range(1.0, 40.0, 0.5, "suffix:1/s") var resposta_inclinacao := 14.9
@export_range(1.0, 40.0, 0.5, "suffix:1/s") var resposta_dedos := 21.0
## Durações das poses do barco; os valores padrão conservam os tempos atuais.
@export_range(0.2, 1.5, 0.01, "suffix:s") var levantar_segundos := 0.62
@export_range(0.2, 1.5, 0.01, "suffix:s") var sentar_segundos := 0.50
@export_range(0.1, 0.8, 0.01, "suffix:s") var sacar_guardar_segundos := 0.22

@export_group("Arremesso")
@export_range(1.0, 30.0, 0.5, "suffix:1/s") var resposta_carga := 10.0
## A carga parte da frente e recua até o ângulo máximo; o preparo traz a vara à frente para soltar a isca.
@export_range(-90.0, 0.0, 1.0, "suffix:°") var angulo_inicio := -27.0
@export_range(-170.0, -95.0, 1.0, "suffix:°") var angulo_recuo := -135.0
@export_range(-65.0, 5.0, 1.0, "suffix:°") var angulo_soltura := -15.0
@export_range(-90.0, 0.0, 1.0, "suffix:°") var angulo_recuperacao := -27.0
## A coluna conserva o recuo por mais tempo que os braços no preparo.
@export_range(0.0, 0.8, 0.01) var inicio_retorno_bracos := 0.15
@export_range(0.0, 0.8, 0.01) var inicio_retorno_tronco := 0.35
@export_range(0.0, 0.3, 0.01, "suffix:rad") var recuo_tronco := 0.12
@export_range(0.0, 0.3, 0.01, "suffix:rad") var recuo_bracos := 0.10
@export_range(0.0, 0.25, 0.01, "suffix:rad") var impulso_tronco := 0.08
@export_range(0.0, 0.25, 0.01, "suffix:rad") var impulso_bracos := 0.09
@export_range(0.2, 0.9, 0.01) var inicio_impulso_corpo := 0.58
@export_range(1.0, 10.0, 0.5, "suffix:1/s") var retorno_impulso_corpo := 5.0
@export_range(1.0, 30.0, 0.5, "suffix:1/s") var decaimento_impulso := 9.0
## Quadro do clipe de arremesso exibido no instante em que a boia sai da ponta.
@export_range(0.35, 0.75, 0.01) var ponto_soltura := 0.52
## Valores acima de 1 seguram a antecipação e aceleram o gesto perto da soltura.
@export_range(1.0, 3.0, 0.05) var aceleracao_preparo := 1.65
## Valores abaixo de 1 fazem o seguimento acontecer logo após a soltura.
@export_range(0.3, 1.0, 0.05) var resposta_seguimento := 0.65
## Flexão adicional da vara no instante da soltura, em radianos.
@export_range(0.0, 0.35, 0.01, "suffix:rad") var chicote_arremesso := 0.14
## Fração do preparo usada para acumular a flexão de soltura.
@export_range(0.2, 0.8, 0.01) var inicio_chicote := 0.65
## Rapidez com que a flexão de soltura desaparece durante o voo.
@export_range(1.0, 10.0, 0.5) var retorno_chicote := 5.0
@export_range(0.0, 0.6, 0.01) var elevacao_arremesso := 0.32
@export_range(0.0, 0.4, 0.01) var seguimento_arremesso := 0.17

@export_group("Espera e fisgada")
@export_range(0.2, 1.0, 0.01, "suffix:s") var duracao_fisgada := 0.46
@export_range(0.0, 0.4, 0.01) var impulso_fisgada_vara := 0.11
@export_range(0.0, 0.3, 0.01) var impulso_fisgada_tronco := 0.12
@export_range(0.0, 0.4, 0.01) var impulso_fisgada_bracos := 0.16
@export_range(0.0, 0.2, 0.005) var alerta_mordida := 0.06
@export_range(0.0, 0.05, 0.001) var oscilacao_espera := 0.023

@export_group("Luta")
@export_range(1.0, 40.0, 0.5, "suffix:1/s") var resposta_direcao := 17.0
@export_range(1.0, 30.0, 0.5, "suffix:1/s") var resposta_elevacao := 10.0
@export_range(0.0, 1.0, 0.01) var coluna_carga := 0.10
@export_range(0.0, 0.8, 0.01) var coluna_bombeio := 0.34
@export_range(0.0, 1.0, 0.01) var coluna_lateral := 0.49
@export_range(0.0, 0.5, 0.01) var agachamento_carga := 0.12
## Resposta corporal aos impulsos do peixe, sem alterar força ou tensão da linha.
@export_range(1.0, 40.0, 0.5, "suffix:1/s") var resposta_arrancada := 18.0
@export_range(1.0, 40.0, 0.5, "suffix:1/s") var resposta_lateral_peixe := 12.0
@export_range(0.0, 0.25, 0.01) var quadril_lateral := 0.07
@export_range(0.0, 0.3, 0.01) var coluna_arrancada := 0.12
@export_range(0.0, 0.3, 0.01) var coluna_puxao_lateral := 0.11
@export_range(0.0, 0.3, 0.01) var bracos_arrancada := 0.10
@export_range(0.0, 0.2, 0.01) var bracos_laterais := 0.06
@export_range(0.0, 0.2, 0.01) var agachamento_arrancada := 0.05
@export_range(0.0, 0.2, 0.01) var vara_arrancada := 0.05
@export_range(0.0, 0.2, 0.01) var vara_lateral_peixe := 0.07

@export_group("Recolhimento")
@export_range(1.0, 30.0, 0.5, "suffix:1/s") var resposta_recolhimento := 12.0
@export_range(0.0, 0.5, 0.01) var coluna_recolhimento := 0.09

@export_group("Mãos")
@export_range(0.0, 1.0, 0.01) var orientacao_pega := 0.64
@export_range(0.0, 0.2, 0.001, "suffix:m") var folga_alcance := 0.012
## Quanto do clipe Pickup usar ao sacar ou guardar.
@export_range(0.05, 0.6, 0.01) var trecho_pega := 0.20
## Fração do gesto antes de a mão começar a fechar sobre a vara.
@export_range(0.0, 0.5, 0.01) var inicio_contato := 0.15
## Fração do gesto na qual a pega já está completa.
@export_range(0.5, 1.0, 0.01) var fim_contato := 0.85

@export_group("Barco")
@export_range(-0.6, 0.0, 0.01, "suffix:m") var altura_em_pe := -0.12
@export_range(-0.6, 0.0, 0.01, "suffix:m") var altura_sentado := -0.28
## Deslocamentos visuais no espaço local do pescador; não alteram colisão nem posição física.
@export var deslocamento_pier := Vector3.ZERO
@export var deslocamento_barco_madeira := Vector3.ZERO
@export var deslocamento_barco_turbo := Vector3(0.0, 0.0, -0.08)

@export_group("Captura")
## Quanto a mão esquerda se aproxima do ponto de recolhimento da rede.
@export_range(0.5, 1.0, 0.01) var alcance_rede := 1.0
@export_range(0.0, 0.2, 0.005, "suffix:m") var margem_rede := 0.045
## Distância do centro da rede para fora da borda durante a captura.
@export_range(0.8, 2.4, 0.05, "suffix:m") var distancia_rede_pier := 1.45
@export_range(0.5, 1.8, 0.05, "suffix:m") var distancia_rede_terra := 0.94
@export_range(0.8, 2.4, 0.05, "suffix:m") var distancia_rede_barco_madeira := 1.25
@export_range(1.2, 2.8, 0.05, "suffix:m") var distancia_rede_barco_turbo := 1.82
