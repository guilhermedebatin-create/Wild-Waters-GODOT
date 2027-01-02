# Como ajustar a pesca no Godot

## Teste uma espécie com F6

Abra [TestarPesca.tscn](../scenes/fishing/TestarPesca.tscn), selecione a raiz **TestarPesca** e procure **Teste de pesca** no Inspetor. Arraste o arquivo do peixe para **Peixe**, selecione a vara e o local e pressione **F6**. A cena usa o mapa e os scripts do jogo. Você começa com o peixe já fisgado e pode jogar a luta inteira. A configuração inicial traz o Dourado no píer com a vara artesanal.

Use **F8** para parar. Mude um parâmetro, salve e repita com **F6**. Mantenha a mesma semente para comparar a sequência de sorteios ou use zero para variar. Suas ações durante a luta também influenciam a sequência. A cena de treino desativa a leitura, a gravação e a exclusão do save normal. **F5** abre o jogo normal.

O treino usa o perfil escolhido mesmo que seja uma cópia fora do catálogo. Alterar um recurso compartilhado e salvá-lo no editor também altera o jogo. Para testar alternativas sem afetar o original, duplique o arquivo antes de editar.

## Aplique os ajustes ao jogo

1. Abra [CanyonSlice.tscn](../scenes/CanyonSlice.tscn). Selecione o nó raiz **CanyonSlice**.
2. No Inspetor, abra **Pesca • batalha → Combate**. Clique no recurso **Batalha de pesca** para expandir as regras. Também é possível abrir [batalha.tres](../data/pesca/batalha.tres) diretamente no painel Arquivos.
3. Para ajustar um único peixe, abra **Peixes → Perfis** ou vá à pasta [data/pesca/peixes](../data/pesca/peixes). Cada arquivo usa o identificador da espécie. O nome completo aparece no recurso.
4. Salve o recurso e reinicie o jogo com **F5**. As configurações pertencem ao projeto e valem também para saves existentes.

Para comparar duas versões, duplique `batalha.tres` e arraste a cópia para **Combate** no nó raiz. As duas versões compartilham os arquivos de peixes. Para isolar uma espécie, duplique o perfil dela, mantenha o identificador e substitua a entrada na lista da cópia. Para voltar ao equilíbrio inicial, reatribua o recurso original.

## O que mexer primeiro

| Resultado desejado | Onde ajustar | Primeiro teste sugerido |
| --- | --- | --- |
| Dourado mais explosivo | [dorado.tres](../data/pesca/peixes/dorado.tres) → Arrancadas | Aumente Impulso de 3,65 para 4. A velocidade de cruzeiro continua igual. |
| Bagre mais resistente | [catfish.tres](../data/pesca/peixes/catfish.tres) → Força e fôlego | Aumente Resistência de 1,23 para 1,35. Força afeta a tensão e a linha cedida. |
| Lambari com pausas curtas | [lambari.tres](../data/pesca/peixes/lambari.tres) → Força e fôlego | Reduza Descanso de 1,75 para 1,4 s. |
| Viradas mais fáceis de acompanhar | Controles | Aumente Aviso antecipado e Tolerância virada. O primeiro avisa antes e o segundo aceita o gesto anterior por mais tempo. |
| Curvas menos bruscas | Movimento | Reduza Curva, em graus por segundo. Giro ajusta a velocidade de rotação do corpo do peixe. |
| Reduzir a dificuldade do teclado | Controles | Aumente Ajuda teclado ou ative Apenas laterais. A trajetória do peixe continua livre. |
| Evitar que o peixe escape rápido por folga | Tensão da linha | Aumente Tempo folga. Ideal min e Ideal max alteram também a faixa do painel e a pontuação. |
| Lutas mais curtas | Energia do peixe | Aumente Desgaste ou diminua Recuperação. Para aumentar a linha recolhida por segundo, ajuste Movimento → Recolhimento. |
| Saltos mais frequentes | Perfil da espécie → Arrancadas | Reduza Intervalo salto. Altura salto em zero desliga os saltos. |
| Menos sinais próximos ao peixe | Interface | Desative Mostrar previsão ou Mostrar indicador. O painel lateral continua exibindo o comando. |

**Ritmo** multiplica a velocidade e encurta o intervalo entre manobras. **Chance investida** controla a probabilidade de o peixe vir na direção do pescador quando houver espaço. **Chance fuga final** é verificada na entrada da última rodada. Valores de chance e de energia vão de 0 a 1. A duração de cada manobra também pode variar entre indivíduos.

## Animação do pescador

Na raiz de `CanyonSlice.tscn` ou `TestarPesca.tscn`, abra **Pesca • animação → Animação pesca**. O recurso `pesca_padrao.tres` controla a mistura de clipes, o saque da vara, o arremesso, a espera, a fisgada e as reações da luta. Duplique o recurso antes de experimentar uma variante. **Ponto soltura** indica o quadro do clipe de arremesso que coincide com a saída da boia; a duração real da preparação continua em **Pesca • ritmo → Fishing Windup Seconds**. Alterar a animação não muda o momento físico da soltura.

Em **Luta**, ajuste **Resposta arrancada** e **Resposta lateral peixe** para definir a rapidez do corpo. **Coluna arrancada**, **Coluna puxão lateral**, **Braços arrancada** e **Quadril lateral** controlam a amplitude. Compare uma arrancada para cada lado e depois solte a direção: a pose deve voltar ao repouso. Esses campos só mudam a apresentação; a resistência do peixe e a tensão continuam no recurso de batalha.

Em **Barco**, os campos **Deslocamento píer**, **Deslocamento barco madeira** e **Deslocamento barco turbo** movem apenas a malha do pescador e o equipamento. Use valores pequenos para corrigir contato visual com assento e borda; a colisão continua na posição do jogador. Em **Captura**, **Alcance rede** e **Margem rede** limitam a extensão do braço esquerdo. O cabo do passaguá acompanha a palma após a pose do personagem.

Ainda em **Captura**, **Distância rede píer/terra/barco madeira/barco turbo** define onde o peixe é recolhido em relação ao jogador ou ao casco. O píer e o barco turbo usam uma distância maior para deixar o aro da rede fora da borda. Para comparar quadros com a mesma semente, execute `tools/capture_animation_review.gd` com `-- <battle|landing> <local 0..3> <vara 0..1> <rótulo>`; as imagens vão para `.godot/animation-review/`.

## Câmera e direção

Abra **Pesca • batalha → Combate → Câmera e direção** no Inspetor. O teste com **F6** usa os mesmos campos que o jogo.

A cada quadro, o jogo mede de onde o corpo do peixe saiu e onde chegou após a inércia e as colisões. Projeta os dois pontos com a câmera já atualizada. Se o peixe nadar para a esquerda enquanto a câmera o acompanha, o comando continua sendo **A**. Se você girar a vista até que esse nado aponte para cima, a seta e a tecla passam a indicar **W**. O analógico segue o ângulo contínuo. A seta branca pequena continua sendo uma previsão.

| Ajuste | Padrão | Como testar |
| --- | --- | --- |
| Compensação câmera | 100% | Desconta o movimento da câmera. Reduza para misturar o deslocamento aparente entre quadros. |
| Suavização direção e Atraso máximo | 0,055 s e 8° | Aumente o tempo para filtrar oscilações. O limite em graus restringe o desvio da seta. Use zero para resposta direta. |
| Velocidade mínima tela | 12 px/s | Abaixo desse valor, a dica pede para aguardar e não há penalidade de direção. O valor se adapta à resolução, com referência em 1080p. |
| Giro mínimo câmera e Tolerância câmera | 30°/s e 0,20 s | Durante um giro rápido, a direção anterior também vale por um instante. Zere a tolerância para exigir a nova direção imediatamente. |
| Foco peixe | 0,46 | Aumente para centralizar mais o peixe. Diminua para aproximar o centro do pescador. |
| Acompanhamento arrancada | 45% | Reduza para a câmera acompanhar mais devagar no pico do impulso. |
| Nado visível | 40% | Aumente para preservar mais deslocamento na tela. Zero desliga o limite de reenquadramento. Perto das bordas a câmera prioriza manter o peixe, a vara e o pescador visíveis. |

Para comparar, deixe a câmera acompanhar a primeira corrida. Na próxima, segure o botão direito e gire a vista, depois use a roda do mouse para mudar o zoom. O giro manual é livre. Quando o peixe está parado, mover a câmera sozinho não cria uma nova direção. Saltos, investidas, sequências e golpes especiais mantêm seus comandos próprios.

## Cenas e controles

- [FightHUD.tscn](../scenes/fishing/FightHUD.tscn) contém o painel, as barras e os textos. Abra a cena no editor 2D para ajustar o layout. Os valores de exemplo são substituídos ao iniciar a luta.
- [FightIndicator.tscn](../scenes/fishing/FightIndicator.tscn) acompanha o peixe. O raio, a previsão e a visibilidade ficam no grupo **Interface** do recurso de batalha.
- Em **Projeto → Configurações do Projeto → Mapa de Entrada**, procure `pesca_` para editar os eixos, teclas e botões. As dicas usam os nomes dos comandos padrão. Ao trocar o mapeamento, confira também [fight_controls.gd](../scripts/fishing/fight_controls.gd).
- As [varas](varas.md) conservam seus próprios prefabs. Preços, iscas, equipamentos e atributos de progressão continuam no catálogo. Para mudar apenas a luta, altere o perfil da espécie.

## Organização do código

| Arquivo em [scripts/fishing](../scripts/fishing) | Responsabilidade |
| --- | --- |
| `fight_settings.gd` e `fish_fight_profile.gd` | Campos tipados, limites, dicas do Inspetor e cálculo das faixas de acerto |
| `fish_run.gd` | Escolha da próxima manobra, velocidade, arco da linha e previsão |
| `fish_screen_motion.gd` | Deslocamento projetado, compensação, suavização e tolerância durante o giro |
| [`fishing_camera_fx.gd`](../scripts/fishing_camera_fx.gd) | Limite de acompanhamento automático, enquadramento e transparência de obstáculos |
| `line_control.gd` | Taxas de tensão, folga, energia, recuperação e recolhimento |
| `fight_controls.gd` | Direção contínua, identificação do dispositivo, comandos e vibração |
| `fight_hud.gd` e `fight_indicator.gd` | Painel e indicação junto ao peixe |

[FishingSystem](../scripts/fishing_system.gd) mantém a autoridade sobre as transições, a fisgada, os golpes especiais, a captura e as recompensas. Cada fisgada cria um novo estado de movimento e de linha. Os recursos de configuração são compartilhados e não armazenam estado da partida.

Para uma espécie nova, registre o ID no catálogo, duplique um perfil semelhante, ajuste **Espécie**, altere o nome do recurso e adicione-o uma vez à lista **Perfis**. Escolha o estilo de movimento e os multiplicadores. O teste de direção detecta entradas ausentes ou repetidas.

## Verificação

Com o projeto já importado, execute na raiz.

```sh
godot --headless --path . --script res://tests/fight_direction_test.gd
godot --headless --path . --script res://tests/fight_camera_test.gd
godot --headless --path . --script res://tests/fishing_camera_test.gd
godot --headless --path . --fixed-fps 60 --script res://tests/fight_preview_test.gd
godot --headless --path . --script res://tests/continuous_test.gd
godot --headless --path . --script res://tests/fishing_presentation_test.gd
```

No teste manual, gire a câmera, acompanhe uma diagonal, deixe a linha frouxa e recupere a tensão. Confira um salto, um ataque especial e uma captura. Repita a experiência no píer, em terra e em cada barco. A vibração requer um controle compatível.
