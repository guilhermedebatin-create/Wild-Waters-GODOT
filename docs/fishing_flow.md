# Fluxo da pesca

## Controles

- `Q` equipa ou guarda a vara. `R` alterna as iscas possuídas.
- Mire na água e segure clique esquerdo ou Espaço. Solte na faixa verde para um arremesso perfeito.
- Aguarde a aproximação. As técnicas livres com `W/A/S/D` ajudam a atrair o peixe.
- Quando aparecer a sequência de ataque, execute as teclas indicadas. Ao surgir **FISGADA**, clique ou pressione Espaço novamente dentro da janela indicada.
- Na batalha, segure clique ou Espaço quando o peixe estiver calmo. Quando ele puxar, solte e incline com `A` ou `D` na direção indicada. `W` ou clique/Espaço durante o salto ativa o crítico. `V` ativa a bobina equipada, carregada alternando `A/D`.
- `Esc` cancela a pescaria. Guardar a vara também cancela.

## Regras

O peixe precisa estar próximo do ponto de queda e dentro da faixa de profundidade da isca. A busca dura até 4,5 segundos sem alvo. Espécies de outra área, adormecidas pelo estado do Golem ou em fuga são excluídas. Trocar o local ou a isca altera os candidatos.

A sequência de ataque abre uma janela de fisgada de aproximadamente 1,2 a 2,6 segundos. A pressão na linha depende da direção, da ação de recolher, da espécie e do equipamento. A tensão de 100% rompe a linha. As rodadas marcam a distância restante, inclusive após golpes especiais.

## Pontuação

Cada captura recebe até 1.000 pontos.

| Componente | Máximo |
| --- | ---: |
| Tamanho relativo à espécie | 400 |
| Arremesso | 100 |
| Sequência de técnicas | 200 |
| Tempo de reação na fisgada | 150 |
| Controle médio da tensão | 150 |

O tamanho continua sendo sorteado dentro da faixa da espécie. O recorde usa centímetros. A pontuação modifica o valor de venda em até 5% para mais ou para menos. Gella entra na carteira quando o balde é vendido. O XP de captura é concedido imediatamente.

O teste automatizado pode ser executado com `godot --headless --path . --script res://tests/fishing_flow_test.gd`.
