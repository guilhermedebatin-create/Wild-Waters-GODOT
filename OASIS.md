# Oásis do Cânion · mapa 1.0

## Ajustes no Godot

Na raiz de CanyonSlice.tscn, abra **Atmosfera do oásis**. A tecla T percorre amanhecer, manhã, tarde, entardecer e noite. K alterna o clima. Manhã e tarde usam a mesma fase de pesca. O save mantém phase_idx e oasis_clock.

| Controle | Padrão | Uso |
|---|---|---|
| ciclo_automatico | desligado | Avança o horário durante o jogo |
| duracao_ciclo | 1200 s | Tempo de uma volta completa |
| transicao_luz | 3 s | Interpolação ao mudar horário ou clima |
| nevoa | 1 | Multiplicador da densidade |
| luz_ambiente | 1 | Luz das áreas em sombra |
| vento_nuvens | 1 | Velocidade das nuvens |

O script world/world_lighting.gd concentra as paletas em KEYS. Em wa_water.gdshader, shallow_color e deep_color controlam pigmento e opacidade. depth_distance controla a passagem entre os tons. Mantenha wave_amp e wave_speed em sincronia com a flutuação. Preserve a transformação local do casco ao alterar a água.

## Reutilização

- WorldLakeProps.setup instancia BrokenArch, OasisBank e PierGear e chama build(self) uma vez após configurar terreno e materiais. As cenas geram as malhas em execução. Precisam das funções de geometria, materiais e altura de WorldLakeProps.
- Em BrokenArch, site_origin e site_yaw (radianos) posicionam o arco. Em PierGear, pier_origin acompanha a origem do píer e deve ser atualizado se ele mudar. As posições pressupõem o referencial do mundo usado por WorldLakeProps.
- OasisBank usa MultiMesh para as copas e a vegetação baixa. Para outra região adapte o centro, os raios e os setores de bank() ao terreno. A semente fixa mantém a distribuição.
- OasisLandscape e world/canyon_geometry.gd geram o relevo. Mantenha coast_distance e bed_shelves coerentes com pesca e navegação.
- No píer, DECKS e RAMP descrevem as superfícies. walkable reserva espaço para os volumes da carga. Ao mover um obstáculo da lagoa atualize também _nav_obstacles.
- world/static_details.gd agrupa filhos diretos de malha primitiva com material compartilhado. Use apenas em conjuntos estáticos com parâmetros de renderização padrão. Os nós originais são removidos. Mantenha pivôs animados, interativos e peças com referências externas fora do grupo.
- Na seção Aquarela do píer, ajuste watercolor_wash_strength, watercolor_paper_strength, pigment_edge_strength e hatch_strength.

## Verificação

Verifique as três atracações, o acesso à estela pelo leste e o acesso à alavanca. Compare os dois cascos em curva e com ondas. Confira o reflexo em contraluz e os colecionáveis à noite. Para medir desempenho compare a mesma câmera, resolução, clima e horário após o aquecimento. As chamadas de desenho incluem as sombras.
