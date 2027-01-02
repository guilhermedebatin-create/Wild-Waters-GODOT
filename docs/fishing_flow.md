# Fluxo da pesca

## Controles

- `Q` equipa ou guarda a vara. `R` alterna as iscas possuídas.
- Mire na água e segure clique esquerdo ou Espaço. Solte na faixa verde para um arremesso perfeito.
- Aguarde a aproximação. As técnicas livres com `W/A/S/D` ajudam a atrair o peixe.
- Quando aparecer a sequência de ataque, execute as teclas indicadas. A última técnica completa a fisgada automaticamente.
- Na batalha, acompanhe a seta com `WASD` ou as setas, combinando duas teclas para as diagonais. Use o analógico esquerdo para girar livremente. A ponta colorida indica a direção atual e o ponto branco mostra sua inclinação. A seta branca menor antecipa a próxima corrida.
- A direção segue o nado no ângulo atual da câmera, descontando o movimento da própria câmera. Ao girar a vista rapidamente, você tem um instante para trocar de comando. Se aparecer **Aguarde o movimento**, não é preciso inclinar a vara. Veja os [ajustes da câmera](ajustar-pesca.md#câmera-e-direção).
- Recolha com o clique esquerdo, Espaço ou RT quando o peixe descansar ou vier na sua direção. Solte ao passar da faixa ideal. No salto, pressione clique, Espaço ou o botão A para tentar um crítico. O modo simplificado também aceita `W` no salto.
- `V` ou `E` ativa a bobina equipada, carregada alternando `A/D`. No controle, use X para a bobina e o direcional digital para comandos e sequências. Y alterna a vara, A faz o arremesso e B cancela a pesca.
- `Esc` cancela a pescaria. Guardar a vara também cancela.

## Regras

O peixe precisa estar próximo do ponto de queda e dentro da faixa de profundidade da isca. A busca dura até 4,5 segundos sem alvo. Espécies de outra área, adormecidas pelo estado do Golem ou em fuga são excluídas. Trocar o local ou a isca altera os candidatos.

A pressão depende da direção, da ação de recolher, da espécie e do equipamento. Mantenha a linha na faixa ideal para cansar o peixe. A energia permanece entre rodadas e volta parcialmente durante as pausas. O peixe pode roubar linha ou tentar uma última fuga. As rodadas marcam a distância restante, inclusive após golpes especiais.

A faixa ideal inicial é de 35% a 65%. Abaixo de 15% começa a contagem de folga. Se o jogador não recuperar a tensão em 1,65 s, o peixe escapa. A tensão de 100% rompe a linha. Em ambos os casos a busca recomeça com a isca na água. Consulte o [guia de ajustes no Godot](ajustar-pesca.md).

## Pontuação

Cada captura recebe até 1.000 pontos.

| Componente | Máximo |
| --- | ---: |
| Tamanho relativo à espécie | 400 |
| Arremesso | 100 |
| Sequência de técnicas | 200 |
| Tempo de reação na fisgada | 150 |
| Controle da tensão na faixa ideal | 150 |

O tamanho continua sendo sorteado dentro da faixa da espécie. O recorde usa centímetros. A pontuação modifica o valor de venda em até 5% para mais ou para menos. Gella entra na carteira quando o balde é vendido. O XP de captura é concedido imediatamente.

O teste automatizado pode ser executado com `godot --headless --path . --script res://tests/fishing_flow_test.gd`.
