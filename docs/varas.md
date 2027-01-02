# Varas de pesca

Use **Q** ou **F** para sacar e guardar a vara. **G** abre a loja e **I** abre a bolsa para trocar um equipamento já adquirido.

| Equipamento | ID salvo | Prefab | Alcance base |
| --- | --- | --- | --- |
| Artesanal | `bamboo` | `vara_artesanal.tscn` | 8 m |
| Esportiva Filgaia | `filgaia` | `vara_esportiva.tscn` | 11,5 m |
| Reforçada a Vapor | `steam` | `vara_esportiva.tscn` | 16 m |
| Ancestral das Runas | `rune` | `vara_esportiva.tscn` | 22 m |

Os identificadores preservam as compras e os equipamentos dos saves anteriores. Em `scripts/filgaia_catalog.gd`, cada entrada associa o prefab ao preço, ao alcance, aos espaços para artefatos e aos multiplicadores de tensão e recolhimento.

## Ajuste dos modelos

Abra os prefabs de `scenes/rods/` no Godot. A origem coincide com a palma direita, a haste aponta para −Z e o eixo Y aponta para cima. O controlador gira o conjunto para a frente do pescador. O acabamento em aquarela reaproveita as texturas originais e os mapas de papel e pigmento da cena.

| Propriedade | Efeito visual |
| --- | --- |
| `length_m`, `grip_offset` | Comprimento total em metros e deslocamento da pega ao longo do eixo da haste. |
| `mirror_handle`, `knob_rest` | Lado da manivela e centro do botão no espaço de repouso do esqueleto, antes do espelhamento. |
| `stiffness`, `resistance` | Rigidez geral e resistência adicional perto da carga máxima. |
| `sensitivity`, `maximum_bend_degrees` | Resposta a cargas pequenas e limite de curvatura. |
| `spring_frequency`, `damping_ratio` | Rapidez da resposta e amortecimento do retorno. |
| `reel_speed` | Radianos por segundo da manivela a 2,35 m/s. O giro em jogo acompanha os metros efetivamente recolhidos. |
| `slack_sag`, `line_radius` | Folga em espera e raio mínimo do fio em metros. |

Para mudar a dificuldade, use `tension_mult`, `reel_mult` e `tol` no catálogo. A barra SINC, as técnicas, as transições de batalha e a captura permanecem em `FishingSystem`.

## Novo equipamento

1. Duplique um prefab e indique o GLB com `Grip`, `Crank` e a cadeia `Flex_00` a `Flex_11`.
2. Preencha `markers` com o dicionário do JSON do modelo. Os prefabs incluem os dados diretamente para dispensar arquivos externos no jogo exportado. Os pesos de cada ponto do carretel e dos passadores devem somar 1. O último passador define o ponto de saída da linha.
3. Ajuste a pega e o botão. Registre o prefab em `FilgaiaCatalog.get_rods()` e documente a [autoria e a licença](../assets/rods/CREDITS.md).
4. Confira o encaixe dos dois pulsos, a trajetória da boia, a flexão lateral e a retirada pela rede. O modo independente usa `set_fishing_state()` com `auto_update` ligado. No jogo, o controlador atualiza a vara uma vez após a pose. O desvio da linha usa o perfil do casco e os volumes das turbinas sem deslocar o peixe.

## Verificação

Execute a partir da raiz após a importação do projeto.

```sh
godot --headless --path . --script res://tests/rod_integration_test.gd
godot --headless --path . --script res://tests/grip_test.gd
godot --headless --path . --script res://tests/fishing_flow_test.gd
```
