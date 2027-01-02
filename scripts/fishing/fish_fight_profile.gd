class_name FishFightProfile
extends Resource
## Configuração de uma espécie. O estado da luta pertence ao encontro, nunca a este recurso.

enum Estilo { DARDOS, ZIGUE_ZAGUE, SALTADOR, MERGULHADOR, RESISTENTE, SERPENTINA, PLANADOR, DOMINANTE }

## Mesmo identificador usado no catálogo e nos saves.
@export var especie: StringName
@export var estilo: Estilo = Estilo.ZIGUE_ZAGUE

@export_group("Arrancadas")
## Velocidade de cruzeiro durante a disputa.
@export_range(0.4, 5.0, 0.05, "suffix:m/s") var velocidade := 1.85
## Multiplicador de velocidade no primeiro impulso de cada manobra.
@export_range(1.0, 5.0, 0.05) var impulso := 3.0
@export_range(0.12, 1.5, 0.01, "suffix:s") var duracao_impulso := 0.42
## Duração média de uma manobra antes da próxima decisão.
@export_range(0.65, 4.0, 0.05, "suffix:s") var intervalo := 1.45
@export_range(0.0, 0.7, 0.01) var chance_investida := 0.16
## Altura fora da água. Zero desativa o salto desta espécie.
@export_range(0.0, 2.0, 0.05, "suffix:m") var altura_salto := 0.0
@export_range(1.0, 10.0, 0.1, "suffix:s") var intervalo_salto := 3.6
@export_range(0.05, 1.5, 0.05, "suffix:m") var profundidade := 0.25

@export_group("Força e fôlego")
## Multiplica a tração e a quantidade de linha que o peixe consegue tomar.
@export_range(0.4, 2.5, 0.05) var forca := 1.0
## Multiplica o tempo necessário para cansar o peixe.
@export_range(0.35, 3.0, 0.05) var resistencia := 1.0
@export_range(0.45, 3.5, 0.05, "suffix:s") var descanso := 1.35
@export_range(0.0, 1.0, 0.05) var chance_fuga_final := 0.35
