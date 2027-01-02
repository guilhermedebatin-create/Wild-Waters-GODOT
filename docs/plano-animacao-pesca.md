# Plano de animação da pesca

Este plano organiza a evolução visual do pescador sem alterar as regras de fisgada, batalha, SINC, linha ou captura. Cada etapa pode ser implementada e validada isoladamente. Os valores de animação ficam em recursos do Godot, editáveis no Inspetor; o estado da partida continua nos sistemas existentes.

## Situação atual

- `PlayerController` escolhe o estado visual e fornece carga, inclinação, fisgada, bombeio, recolhimento e progresso do arremesso.
- `PlayerModel` carrega os clipes Meshy e Mixamo no `AnimationPlayer`, seleciona um clipe por estado, altera alguns ossos de forma procedural e resolve o alcance das mãos.
- `FlexibleRod` e os prefabs das duas varas controlam flexão, manivela e linha. A posição das mãos é atualizada depois da pose; o ajuste de fim de quadro da etapa inicial já foi feito.
- A luta usa o mesmo clipe `FishingIdle` da espera. A diferença visual depende sobretudo da inclinação do corpo e dos ajustes procedurais. As transições, amplitudes e tempos estão espalhados por números no código.
- O arremesso e as transições do barco usam trechos de clipes buscados por progresso. Isso limita a edição visual e pode causar mudanças bruscas entre fases.

## Organização proposta

| Responsável | Dados que recebe | Entrega |
| --- | --- | --- |
| `FishingSystem` | Entrada e estado da pesca | Eventos e valores de jogo existentes. Continua sendo a autoridade da pesca. |
| `PlayerController` | Estado da pesca e locomoção | Um contexto de pose por quadro: fase, progresso, carga, direção, bombeio, recolhimento, barco e equipamento. Continua posicionando a vara. |
| `PlayerModel` | Contexto de pose e perfil de animação | Seleção e mistura de clipes, pose aditiva do corpo e alvos das mãos. Aplica as correções depois da amostragem dos clipes. |
| `FlexibleRod` | Transformação da pega, carga, direção e metros recolhidos | Flexão, ponta, passadores, manivela e linha, como já faz. Cada prefab mantém seus atributos. |
| Recursos de animação | Valores de apresentação | Tempos, curvas, amplitudes, limites e deslocamentos ajustáveis no Inspetor, sem valores mutáveis da partida. |

Criar um recurso tipado de apresentação, por exemplo `FishingPoseProfile`, em `data/animacao/`, atribuído ao `PlayerModel`. Agrupar no Inspetor: **Transições**, **Arremesso**, **Fisgada**, **Luta**, **Recolhimento**, **Mãos** e **Barco**. Separar um contexto de pose transitório dos recursos salvos. Manter o `AnimationPlayer` e os clipes atuais; introduzir `AnimationTree` somente quando uma mistura de clipes comprovadamente exigir isso. A pose procedural deve ocorrer após a avaliação dos clipes e antes da sincronização final da vara e da linha.

## Etapas

### 1. Base de poses e parâmetros

Extrair os valores de apresentação hoje embutidos em `PlayerModel` e `PlayerController` para o perfil. Dar nomes claros às fases e centralizar a passagem dos sinais visuais. Trocar suavizações dependentes de quadros por tempos em segundos. Separar, no código, escolha de clipe, mistura, ajustes de corpo e contato das mãos.

**Aceite:** ajustar tempos e intensidades no Inspetor sem editar GDScript; manter o comportamento visual inicial com os valores padrão; `player_motion_test`, `grip_test` e `rod_integration_test` passam a 30, 60 e 120 FPS onde aplicável.

**Implementado:** `data/animacao/pesca_padrao.tres` reúne os ajustes iniciais de transição, arremesso, luta, recolhimento, mãos e altura no barco. O recurso aparece em **Pesca • animação → Animação pesca** na raiz de `CanyonSlice.tscn` e `TestarPesca.tscn`. Duplique o `.tres` para comparar ajustes sem alterar o padrão. A inclinação do modelo agora usa tempo em segundos, como as demais respostas suavizadas.

### 2. Empunhadura e transições básicas

Refinar o ato de sacar e guardar a vara, a passagem entre espera e ação e o contato dos dois pulsos com as duas manivelas. Ajustar alvos e limites de alcance por perfil, preservando as dimensões próprias de cada prefab. Evitar que a mão atravesse o tronco ou que o cabo salte na troca de fase.

**Aceite:** as mãos acompanham a pega e a manivela em terra, no píer e nos dois barcos; a transição não cria salto visível na vara; `grip_test` e `rod_integration_test` passam. Registrar vídeo curto das transições para comparação visual.

**Implementado:** os tempos de levantar, sentar, sacar e guardar, o trecho do clipe Pickup e a janela de contato ficam no perfil. O peso da pega conduz o fechamento dos dedos, o alcance dos braços e o trajeto da vara entre a posição guardada e a mão. O teste de empunhadura agora cobre saque e guarda com ambas as varas e tempo personalizado. A revisão visual nas cenas de jogo ainda deve conferir cruzamentos com cenário e corpo.

### 3. Arremesso, espera e fisgada

Organizar antecipação, impulso, soltura, recuperação, espera e reação à mordida em fases com progresso explícito. Alinhar o instante de soltura com a boia e a linha. Dar leitura visual à fisgada pelo tronco, ombros e ponta da vara, respeitando a carga real.

**Aceite:** começo e fim do arremesso são contínuos; boia e mãos não se desencontram no instante de soltura; fisgada é perceptível sem exagero; testes de fluxo e apresentação da pesca passam.

**Implementado:** a pose de arremesso usa o progresso de `CAST_WINDUP` e `CAST_FLIGHT` do `FishingSystem`; `Ponto soltura` no perfil define o quadro do clipe compartilhado pelas duas fases. Espera e mordida têm oscilação e alerta ajustáveis; a fisgada adiciona uma reação curta à vara, ao tronco e aos braços. `cast_pose_test.gd` verifica a continuidade no instante de soltura com as duas varas. A revisão visual ainda deve conferir o contato das mãos e a silhueta durante o voo da boia.

**Refino do arremesso:** `Aceleração preparo` retém a antecipação e acelera o clipe até a soltura; `Resposta seguimento` antecipa o gesto de recuperação no voo. A vara acumula uma flexão curta no fim do preparo e a descarrega progressivamente após a boia sair da ponta. `Chicote arremesso`, `Início chicote` e `Retorno chicote` ficam no mesmo recurso do Inspetor. O instante de soltura continua ligado à troca real entre `CAST_WINDUP` e `CAST_FLIGHT`, sem mudar o alvo ou a trajetória da isca.

**Amplitude da vara:** `Ângulo recuo`, `Ângulo soltura` e `Ângulo recuperação` definem o arco completo no Inspetor. Durante a carga a ponta percorre da frente para trás conforme a força; após soltar o botão, o preparo traz a vara à frente. A isca fica presa à ponta durante a carga e o preparo, e parte da posição atual da ponta quando começa o voo. O teste de arremesso verifica a posição da ponta e da isca nas duas varas.

No barco, **Esc** ou **Q/F** durante a pesca apenas cancelam a ação atual e mantêm a vara equipada. **Z** guarda a vara e retorna ao leme; no controle, use **B** para cancelar e **Start** para dirigir. **Q/F** no modo de navegação continua equipando a vara.

### 4. Luta e recolhimento

Usar os sinais já existentes de direção, esforço, bombeio, arrancada e recolhimento para compor uma reação corporal contínua. Distribuir o esforço entre quadril, coluna, ombros e braços; manter os pés estáveis. Vincular a mão de apoio à manivela e o giro aos metros efetivamente recolhidos, inclusive quando o peixe rouba linha. Expor limites e resposta de cada parte no perfil.

**Aceite:** arrancadas e mudança de direção têm resposta legível; a pose relaxa quando a tensão cai; não há mudança brusca ao inverter o lado; manivela, mão e linha seguem o mesmo quadro; testar com peixe leve e pesado, ambas as varas e câmera em movimento.

**Implementado:** a velocidade do peixe é convertida para o eixo lateral do pescador e combinada com `Pull.surge` e `Pull.impact`. As respostas suavizadas movem quadril, coluna, braços e vara; os pés mantêm a compensação de agachamento existente. Os limites e tempos ficam no perfil de animação. A manivela continua usando `line_retrieved`, que informa os metros efetivamente recolhidos. `fight_pose_test.gd` cobre as duas varas, inversão de lado, retorno ao repouso e parada da manivela. Falta comparar visualmente peixes leves e pesados com câmera em movimento.

### 5. Barcos, píer e captura

Ajustar as mesmas fases aos dois barcos e ao píer, incluindo sentar, levantar, sacar, guardar, lutar e alcançar a rede. Usar âncoras locais para assento e apoio quando o cenário exigir, sem duplicar a lógica da pesca. Garantir que a captura não deixe a mão presa à vara quando ela passa para a rede.

**Aceite:** pés, assento, mãos e vara não atravessam casco, borda ou píer nas poses principais; a rede alcança o peixe; `player_motion_test`, `grip_test` e testes de captura passam nos dois barcos.

**Implementado:** deslocamentos visuais separados para píer, barco de madeira e barco turbo ficam no perfil, sem mudar a posição física ou as colisões do jogador. O barco turbo usa um pequeno deslocamento para a proa como ponto de partida. A mão esquerda limita o alcance até a rede, e o passaguá é atualizado depois da pose final, com o cabo terminando na palma. `landing_pose_test.gd` cobre terra, píer e os dois barcos com ambas as varas; a conferência visual de cruzamentos com casco e píer permanece na etapa de revisão.

### 6. Revisão visual e acabamento

Comparar vídeos das mesmas sequências em 30, 60 e 120 FPS; ajustar curvas e amplitudes no Inspetor. Verificar silhueta, contato, peso, transições e legibilidade da força do peixe a partir da câmera normal do jogo. Documentar os parâmetros finais e remover ajustes antigos que tenham perdido função.

**Aceite:** uma sessão completa, da equipagem à captura ou fuga, funciona em terra, píer e barcos com as duas varas; não há regressão nos testes de pesca; os parâmetros usados e a cena `TestarPesca.tscn` permitem repetir a avaliação.

**Revisado:** a cena `TestarPesca.tscn` foi capturada em terra, píer e nos barcos de madeira e turbo, com ambas as varas. Quadros da mesma batalha em 30, 60 e 120 FPS mantiveram a pose, o contato e a linha visualmente consistentes. A revisão revelou que a rede ficava sob a borda do píer e próxima ao flutuador turbo; as distâncias de captura foram corrigidas e expostas no perfil. Os testes de pose, vara, fluxo e apresentação passaram. As imagens de revisão são geradas por `tools/capture_animation_review.gd` em `.godot/animation-review/`. Uma sessão jogada manualmente com todos os comandos ainda é necessária para avaliar ritmo e sensação de controle.

## Sequência de execução

Implementar uma etapa por vez, com uma alteração pequena e verificável. Antes de ajustar poses, salvar uma referência visual com a mesma espécie, vara e posição de câmera. Em cada etapa: alterar o perfil e a camada visual, executar os testes relevantes, conferir no Godot com `TestarPesca.tscn` e comparar a referência. Só então avançar à etapa seguinte. Mudanças de equilíbrio da batalha ficam fora deste plano.
