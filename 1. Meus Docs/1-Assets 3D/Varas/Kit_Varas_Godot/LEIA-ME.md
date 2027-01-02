# Kit de varas flexíveis — Godot 4

**Objetivo:** testar e integrar duas varas com flexão procedural tridimensional e linha dinâmica ao jogo de pesca existente. Este é um projeto independente; não altera o repositório do jogo.

## Teste rápido (não precisa do Blender)
1. Extraia o ZIP por completo.
2. Abra o Godot 4. No gerenciador de projetos, importe o arquivo `project.godot`.
3. Aguarde a importação dos modelos GLB e texturas. Pressione F5.
4. Troque entre vara artesanal e esportiva. Teste a tensão da linha, movimento lateral e inclinação. Desative "Simular peixe puxando" para controle manual. "Recolher linha" gira a manivela e aproxima o alvo. "Soltar tensão" libera a flexão.
5. O cilindro de apoio e a esfera que representa o anzol são somente elementos de teste; não são assets do jogo.

## Conteúdo

| Local | O que contém |
|---|---|
| `assets/artesanal.glb` | Vara de madeira, aproximadamente 2,05 m; linha fixa removida, texturas preservadas, haste neutralizada, rig. |
| `assets/esportiva.glb` | Vara de aproximadamente 1,99 m; suporte, linha e boia removidos, texturas preservadas, haste neutralizada, rig. |
| `assets/*.json` | Coordenadas e pesos dos passadores e saída do carretel; necessários para a linha acompanhá-los. |
| `prefabs/vara_artesanal.tscn`, `prefabs/vara_esportiva.tscn` | Cenas reutilizáveis, já configuradas, prontas para instanciar. |
| `scripts/fishing_rod.gd` | Componente FlexibleFishingRod; lógica visual reutilizável. |
| `scripts/demo.gd`, `demo.tscn` | Cena de testes interativa. |
| `source/*.blend` | Arquivos editáveis com texturas empacotadas. Pasta ignorada pelo Godot; Blender não é necessário no jogo. |
| `scripts/test_rod.gd` | Teste automatizado do comportamento das duas varas. |
| `preview.png` | Render de inspeção das malhas: artesanal à esquerda, esportiva à direita; em repouso acima e curvadas abaixo. |

## Arquitetura e integração

A raiz de cada vara fica no ponto de empunhadura, com eixo longitudinal **-Z (frente)** e Y para cima no Godot. Use um Marker3D ou BoneAttachment3D na mão do personagem, ajuste a rotação local conforme a animação e instancie o prefab escolhido. A raiz controla a inclinação geral; o esqueleto controla a flexão adicional da haste. Não modifique a hierarquia de 14 ossos sem atualizar os JSON.

- `Grip`: base rígida, cabo e corpo da carretilha.
- `Flex_00` a `Flex_11`: 12 ossos com influência gradual ao longo da haste.
- `Crank`: osso independente da manivela.
- `set_fishing_state(anzol_global, tensao_01, recolhendo, linha_ativa)`: atualize a cada frame com dados do sistema de pesca existente.
- `get_tip_global_position()`: ponto final da vara para arremessos, efeitos, câmera e outros sistemas.
- `auto_update`: já habilitado nos prefabs; caso seja desativado, chame `update_rod(delta)` manualmente, uma única vez por frame.
- `stiffness`, `maximum_bend_degrees`, `spring_frequency`, `damping_ratio`, `slack_sag`, `line_radius`, `reel_speed`: parâmetros ajustáveis no Inspector. Os valores de exemplo são provisórios.

Exemplo (o prefab já está instanciado como filho da mão):

```gdscript
@onready var rod: FlexibleFishingRod = $Hand/Marker3D/VaraArtesanal
func _process(_delta: float) -> void:
    # Exemplos: substitua pelas variáveis reais do seu sistema.
    rod.set_fishing_state(hook_global_position, tension_normalized, is_reeling, is_line_active)
```

### Limites e próximas etapas
- A linha usa uma malha tubular atualizada em tempo real. A folga é representada por uma curva analítica; ainda não é uma corda Verlet com colisões, interação hidrodinâmica ou cálculo físico de resistência.
- O giro da manivela não calcula força de recolhimento. O sistema de pesca do jogo deve continuar responsável pela fisgada, tensão, força do peixe, linha rompida, controle de comprimento e captura.
- Não contém animações do personagem, áudio, física do barco, água do projeto original ou integração com a barra SINC.
- As hastes foram endireitadas por processamento geométrico e os pesos gerados automaticamente. A posição dos passadores foi estimada a partir das geometrias existentes; verificar encaixe visual na mão e pequenos ajustes com a câmera definitiva.
- Os modelos mantêm o estilo visual das texturas originais; a vara esportiva é propositalmente mais realista. A artesanal é a recomendação inicial para a direção artística do jogo.
- Testado em Godot 4.8 em modo headless e renderizado no Blender 4.3.2 para inspeção de malha. Não foi testado o desempenho gráfico ou integração no projeto principal.

## Teste automatizado

Após importar, execute:
```bash
godot --headless --path . --script res://scripts/test_rod.gd
```
O teste verifica quantidade de ossos, movimento da ponta na vertical e lateral, imobilidade da saída do carretel, rotação da manivela, extensão da linha ao alvo e retorno ao repouso. Resultado esperado: APROVADO.

## Licenças e atribuição

**Vara artesanal** — "Stylized Old Fishing Rod Low Poly", de alexi.smnd. Original: https://sketchfab.com/3d-models/stylized-old-fishing-rod-low-poly-82973c905293422b8c47e0bf82170757  
Autor: https://sketchfab.com/alexi.smnd  
Licença indicada no GLB original: CC BY 4.0 — https://creativecommons.org/licenses/by/4.0/  
Modificações: endireitamento, remoção de linha, ajuste de escala, criação de esqueleto, pesos e passadores virtuais. Manter esta atribuição nos créditos do jogo e em distribuições do asset.

**Vara esportiva** — "Fishing Rod", Grab3D (https://grab3d.com), integrante do Cozy Camping & Outdoor Kit. Licença indicada nos metadados do GLB original: CC0 1.0 — https://creativecommons.org/publicdomain/zero/1.0/  
Modificações: remoção de suporte, boia e linha, endireitamento, rigging e passadores virtuais.

As licenças acima foram obtidas diretamente dos metadados dos arquivos fornecidos pelo usuário.
