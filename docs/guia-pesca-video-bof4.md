# Guia de referência: apresentação da pesca

Referência observada: [Breath of Fire 4 Catching the Crown fishes](https://www.youtube.com/watch?v=BSy10OFDuoU), vídeo de 19:38. Este documento descreve comportamentos e relações entre personagem, isca, peixe, câmera e interface para criar uma solução própria no Wild Waters. Não pressupõe copiar animações, interface, sons ou música do jogo de referência.

## O que aparece no vídeo

O vídeo reúne várias capturas e corta parte da preparação entre elas. Os tempos abaixo são pontos de observação, não durações de animação:

| Trecho | Observação direta | Leitura para o nosso jogo |
| --- | --- | --- |
| 0:11 | Personagem perto da margem, vara curvada, barra horizontal com zona central destacada, distância em metros e medidor vertical. | O esforço é legível simultaneamente no corpo, na vara e nos instrumentos. |
| 0:26–0:31 | A mensagem de captura aparece sobre a cena. O personagem ergue um braço; em seguida entra uma ficha com peixe, tamanho, pontos e recorde. | Dar um instante de reação corporal antes de abrir o resultado. |
| 0:59 | O pescador fica no mesmo ponto e continua voltado para a água; a vara muda de inclinação conforme a luta. | Manter pés e centro de apoio estáveis, variando tronco, braços e vara. |
| 2:55–4:55 | O peixe/isca atravessa a água, produz círculos e respingos; a câmera acompanha o alvo. Quando o pescador sai do enquadramento principal, ele aparece numa pequena vista no canto. | Priorizar a água sem perder a leitura da reação do corpo. |
| 4:55 e 17:23 | A distância aparece junto da barra horizontal. A zona central continua destacada durante as mudanças de distância; o medidor vertical permanece na lateral. | Distância, tensão e esforço precisam permanecer legíveis durante as arrancadas. |

O vídeo não permite determinar com segurança os quadros exatos de recuo e soltura do arremesso. A proposta detalhada abaixo usa as fases já existentes no projeto e a intenção visual observada: uma ação corporal contínua que liga a ponta da vara à isca. O player estava sem áudio na inspeção; as categorias sonoras adiante são **requisitos de design a testar**, não transcrições dos efeitos do vídeo. A legenda automática é fragmentada e não oferece informação técnica confiável sobre os sons.

## Gramática corporal para Wild Waters

### 1. Preparar e lançar

O pescador fixa os pés e aponta peito e quadril para a região escolhida. O braço dominante segura o cabo; a outra mão estabiliza a vara. Na carga, a ponta começa à frente e vai para trás conforme o medidor sobe. Ombros e tronco acompanham com amplitude menor que a vara; a mão não troca de lado nem atravessa o corpo. A isca permanece presa à ponta. Quando o jogador solta o comando, quadril e ombros iniciam o retorno, os braços conduzem o cabo e a vara avança mais rapidamente que o tronco. A ponta acumula e descarrega flexão. **A isca deixa a posição real da ponta no quadro de soltura**, e a linha começa a desenrolar nesse mesmo quadro. Há seguimento curto dos braços, depois amortecimento até a pose de espera.

No projeto, `CHARGING → CAST_WINDUP → CAST_FLIGHT → WAITING` já separa essas fases. `FishingPoseProfile` já expõe ângulos, curvas e ponto de soltura. Refinar a sincronia entre o clipe `FishingCast`, a IK das mãos, a flexão dos 12 ossos e `FishingSystem.present_rod`; não criar uma segunda lógica de arremesso.

**Parâmetros:** ângulos de frente/recuo/soltura/repouso; atraso do tronco; atraso dos ombros; duração do preparo; quadro de soltura; intensidade e amortecimento do chicote; velocidade de estabilização; variação por rigidez da vara.

### 2. Conduzir a isca na água

Após o impacto, o corpo relaxa sem perder a prontidão. O pescador alterna pausas com pequenas ações de punho e antebraço. Um toque curto cria deslocamento curto da isca e uma ondulação pequena; uma puxada sustentada envolve mais ombro e desloca a isca de forma contínua; a pausa deixa a linha e a ponta assentarem. A mão da manivela gira somente quando existe linha efetivamente recolhida. A isca não deve mover vários metros enquanto as mãos e a ponta parecem imóveis. Ondas, respingos e áudio respondem ao **movimento real** e ao tipo de isca, não apenas ao botão.

Preservar `FishingSystem` e as técnicas SINC. Expor amplitude corporal, pulso de vara, atraso da isca, inércia na água, tamanho da ondulação e tempo de descanso por perfil de isca. Cada técnica deve ser reconhecível pela cadência de corpo, ponta, isca e água.

### 3. Mordida, fisgada e batalha

Na mordida, a ponta dá um sinal rápido antes do corpo: pequena queda ou puxão, breve pausa e resposta do pescador. Na fisgada, o tronco recua, os cotovelos aproximam a vara do centro de força e a ponta cede antes de voltar. Durante a batalha, os pés ficam estáveis; quadril e tronco acompanham a direção do peixe com atraso, ombros e braços corrigem mais rápido, e a vara faz a leitura mais imediata. Arrancadas precisam produzir uma sequência visível: peixe acelera → linha estica → ponta cede → braços absorvem → corpo compensa → retorno amortecido. Sem tensão, todos esses elementos relaxam.

O alvo da direção já é calculado em `FishScreenMotion` com compensação da câmera. A pose e o indicador devem usar **o mesmo vetor de direção exibido na tela**, inclusive com analógico 360°. `FishRun`, `LineControl`, `FightControls` e os perfis existentes continuam governando a luta. O projeto deve preservar a barra SINC e as técnicas. Variações de espécie devem alterar frequência e força das arrancadas, tempo de descanso e mudanças de direção, sem trocar a base da animação.

**Parâmetros:** atraso quadril/tronco/braços; alcance lateral; ganho por tensão; resposta ao impulso; limite da flexão; amortecimento; limiar de folga; ritmo de manivela; peso da reação por espécie.

### 4. Câmera, distância e presença do pescador

A distância do peixe, em metros no plano da água, fica próxima à informação de tensão e muda suavemente. Em distâncias curtas, o enquadramento mantém pescador, vara e peixe legíveis. Em distâncias grandes, a câmera pode privilegiar a isca/peixe. Quando o personagem fica pequeno, encoberto ou fora de quadro por tempo suficiente, uma vista pequena e discreta mostra seu tronco, braços e vara. A vista entra e sai com histerese para não piscar em cada movimento de câmera. Ela não deve cobrir a isca, o peixe, a indicação de direção ou a zona central da barra.

`FishingCameraFx` já calcula enquadramento e oclusão; `CanyonSlice` já controla a câmera e possui um `SubViewport` para a ficha de captura. Criar uma vista específica para o pescador apenas se o ajuste de enquadramento existente não resolver a perda de leitura. O custo de renderização precisa ser medido, sobretudo nos dois barcos. Reutilizar a pose do mesmo personagem; uma câmera secundária pode enquadrá-lo, sem duplicar sua simulação.

**Parâmetros:** distância de ativação; tamanho projetado mínimo do personagem; tempo de entrada/saída; posição e escala da vista; margem segura da interface; frequência de atualização da câmera secundária.

### 5. Interface de esforço

No vídeo, a barra horizontal tem uma região central em destaque e convive com uma leitura vertical de esforço e o número de metros. Para Wild Waters, a barra atual de tensão do `FightHUD` e sua `FaixaIdeal` já fornecem o núcleo dessa leitura. Melhorar a hierarquia: valor atual, faixa ideal, perigo de ruptura e folga devem ser distinguíveis em um olhar; a distância fica adjacente; a energia do peixe continua disponível, mas não deve competir com a tensão. A indicação de direção 360° permanece perto do peixe quando ele está visível. O medidor central deve expressar **tensão atual dentro de uma faixa desejada**, não um segundo valor sem significado.

Testar as leituras no tamanho normal da câmera, em terra, píer e barcos. Usar cor, posição e movimento, sem depender somente da cor. Efeitos de perigo devem ser breves e proporcionais; a barra não pode vibrar continuamente em valores estáveis.

### 6. Som e retorno de ação

Planejar sons originais em camadas: movimento da vara no ar; liberação de linha; impacto e tipo de isca na água; pulso de isca; aproximação/mordida; fisgada; resistência da linha; flexão crítica da vara; recolhimento real; respingos por tamanho do peixe; captura e fuga. A intensidade e a altura variam dentro de limites pequenos para evitar repetição mecânica. Sons 3D pertencem à água/peixe; sinais de interface e esforço próximo pertencem ao jogador. Reduzir competição com água, vento e música. Evitar um aviso idêntico a cada quadro da barra.

`FishingAudio` já possui canais e cues de arremesso, aproximação, mordida, fisgada, técnicas, erro, fuga e esforço. Evoluir esse banco com eventos explícitos e controle de prioridade, intervalo mínimo, volume e espacialização. Criar e usar materiais sonoros próprios do projeto; não extrair áudio do vídeo.

### 7. Vitória e ficha de captura

Quando o peixe chega à margem, o corpo não deve saltar direto da luta para uma comemoração. Primeiro reduz a tensão e a vara perde carga; depois o pescador puxa ou usa a rede, acompanha o peso e levanta o peixe. O braço livre pode celebrar só quando o peixe estiver seguro. A câmera oferece um quadro curto do personagem e da captura antes da ficha. A ficha mostra espécie, imagem/modelo, tamanho, raridade, recorde, pontuação e destino do peixe, quando aplicável. Entrada e saída devem respeitar o controle do jogador, sem cortar a pose no meio.

`LANDING`, `play_catch_reveal`, a rede, a ficha e o `SubViewport` já existem. Ajustar o encadeamento e os sinais; não criar um sistema paralelo de captura. A variante em barco precisa manter pés, rede e peixe acima do casco. A ficha deve tolerar peixes longos, raros e lendários sem cortar o modelo.

## Plano em etapas

| Etapa | Entrega | Principais arquivos/sistemas | Aceite |
| --- | --- | --- | --- |
| 0. Referência reproduzível | Cena de teste com uma captura curta e outra longa, ambas as varas, quatro locais; capturas de quadro e logs de eventos. | `TestarPesca.tscn`, `tools/capture_animation_review.gd`, perfis | Comparar os mesmos estados, câmera e espécie após cada etapa. |
| 1. Arremesso corporal | Poses contínuas de carga, recuo, impulso, soltura e seguimento; isca sai da ponta real. | `PlayerModel`, `PlayerController`, `FishingPoseProfile`, `FishingSystem` | Sem salto de mãos, vara, linha ou isca nos limites de estado; funciona nas duas varas. |
| 2. Isca e água | Pequenos impulsos, pausas, deslocamento e ondulações distintos por técnica e isca. | `FishingSystem`, prefabs de isca, linha procedural | A isca reage ao corpo e ao recolhimento; nenhuma linha atravessa o barco. |
| 3. Mordida e luta | Reação em cadeia do peixe até o corpo, arrancadas legíveis, recuperação amortecida. | `FishRun`, `LineControl`, `PlayerModel`, `FlexibleRod` | O mesmo vetor 360° orienta peixe, indicador e pose; tensão alta e folga têm silhuetas diferentes. |
| 4. Interface | Barra de tensão com zona central legível, energia e metros claros em todas as resoluções. | `FightHUD.tscn`, `fight_hud.gd`, perfis de combate | Jogador identifica em até um olhar: perigo, faixa ideal, distância e direção. |
| 5. Câmera e vista do jogador | Enquadramento adaptativo e vista pequena condicional, com entrada/saída estáveis. | `FishingCameraFx`, `CanyonSlice`, UI | Peixe/isca continuam visíveis; a reação do pescador também, sem queda relevante de FPS. |
| 6. Som | Cues originais sincronizados com eventos físicos e visuais, mix com ambiente. | `FishingAudio`, `FishingSystem`, iscas | O som de recolhimento para quando a linha não anda; eventos intensos são audíveis sem saturar. |
| 7. Captura | Transição luta → rede → reação → ficha com informação completa. | `LANDING`, `CanyonSlice`, cena da ficha | Terra, píer e barcos sem cruzamentos; resultado fecha e devolve controle corretamente. |
| 8. Revisão | Ajuste no Inspetor, sessão completa, testes e comparação de vídeo. | `.tres`, testes de pesca, cena de treino | Fluxo do arremesso à captura/fuga estável a 30, 60 e 120 FPS. |

Em cada etapa, manter a regra da pesca separada da apresentação. Expor parâmetros em `Resource` com nomes, unidades e limites no Inspetor. Evitar números novos escondidos em `CanyonSlice`. Registrar ao menos um quadro antes/depois e um teste funcional do estado alterado. Não alterar o equilíbrio dos peixes apenas para esconder problemas de animação.

### Etapa 1 implementada: arremesso corporal

`PlayerController` conserva a carga do corpo no instante em que o botão é solto. Durante `CAST_WINDUP`, os braços começam a voltar antes da coluna e o impulso do corpo chega ao pico na soltura; durante `CAST_FLIGHT`, o seguimento amortece até a espera. `PlayerModel` aplica essas poses sobre `FishingCast` antes da IK das mãos. Os pés não recebem deslocamento adicional. `FishingPoseProfile` expõe ângulo inicial, recuo, soltura, recuperação, início de retorno de braços/tronco e intensidade e retorno do impulso. O preparo passou a 0,22 s no parâmetro `windup_seconds` de `FishingSystem`, ainda ajustável no Inspetor. O ângulo inicial e o de recuperação se alinham à pose de espera para reduzir saltos.

`cast_pose_test.gd` cobre as duas varas, contato da mão com o cabo, antecipação, soltura, retorno ao repouso e a transição física iniciada por `handle_action_release`. Nela, a isca permanece na ponta durante o preparo e a trajetória começa no último ponto real da ponta. `tools/capture_animation_review.gd` aceita `charge_front`, `charge_rear`, `cast_mid`, `cast_release` e `cast_flight` para repetir os quadros nas quatro posições e nas duas varas. As imagens ficam em `.godot/animation-review/` e são apenas referências locais.

**Próxima dependência:** etapa 2, condução da isca. Vincular impulsos de punho, ponta, linha, água e som ao deslocamento real de cada isca, usando as técnicas existentes.

## Prompt mestre para executar as etapas

> Trabalhe diretamente no projeto Godot em `E:\Wild Fishing\wild-waters-filgaia`, usando `docs/guia-pesca-video-bof4.md` e o vídeo [Breath of Fire 4 Catching the Crown fishes](https://www.youtube.com/watch?v=BSy10OFDuoU) como referência de **comportamento**, sem reproduzir assets ou sons do vídeo. Execute **somente a etapa [N]** do plano, mas entregue implementação completa e testada dessa etapa. Antes de editar, examine o estado atual dos scripts, cenas, perfis e alterações locais; preserve trabalho existente. Reutilize `FishingSystem`, `PlayerController`, `PlayerModel`, `FlexibleRod`, `FishRun`, `LineControl`, `FishScreenMotion`, `FishingCameraFx`, `FightHUD`, `FishingAudio`, a barra SINC e o sistema de captura. Mantenha a simulação separada da apresentação. Para a etapa, exponha controles com unidades e limites em recursos editáveis no Inspetor, organize as transições sem saltos e sincronize corpo, mãos, vara, linha, isca, peixe, água, câmera, interface e áudio pelos eventos reais. Teste ambas as varas em terra, píer, barco de madeira e barco turbo. Execute os testes relevantes e a cena `TestarPesca.tscn`; capture quadros comparáveis dos instantes alterados. Corrija regressões antes de concluir. Ao final, informe arquivos modificados, parâmetros novos, testes feitos, observações visuais e limitações reais. Atualize este guia com o resultado da etapa e a próxima dependência.

### Complementos específicos para o prompt

1. **Etapa 1:** validar frente → recuo durante a carga e recuo → soltura no preparo. Medir posição da isca e da ponta no mesmo quadro; a trajetória física começa no último ponto da ponta. Conferir tronco, ombros, cotovelos, mãos e flexão da vara.
2. **Etapa 2:** mapear cada técnica e cada isca para gesto, deslocamento na água e rastro. Recolhimento visual deve depender de metros reais de linha, com pausa, folga e retomada.
3. **Etapa 3:** criar uma tabela de eventos peixe/linha/vara/corpo por força e direção, inclusive arrancada, inversão, descanso e aproximação. Testar câmera em movimento e comando analógico.
4. **Etapa 4:** medir legibilidade no viewport normal, sem cobrir SINC nem direção. A faixa central e os números devem refletir exatamente a simulação.
5. **Etapa 5:** ativar vista pequena apenas quando o pescador perder leitura. Usar histerese, respeitar áreas seguras da UI e medir custo do `SubViewport`.
6. **Etapa 6:** verificar cues por evento e mixar com água, vento e música. Produzir sons próprios; não copiar a trilha ou os efeitos da referência.
7. **Etapa 7:** conferir ordem física e visual da captura: peixe perto, linha curta, rede/mão, alívio da vara, reação, ficha, retorno ao controle.
8. **Etapa 8:** comparar capturas equivalentes e executar sessão manual completa, inclusive cancelamento, falha, fuga, peixe leve/pesado e troca de vara.
