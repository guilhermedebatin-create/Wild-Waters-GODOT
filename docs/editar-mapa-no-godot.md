# Editar o mapa 1.0 no Godot

Abra `scenes/CanyonSlice.tscn` no editor 3D.

- Em **CampBuildings**, mova e rotacione as construções existentes.
- Em **CampAssets** e **NatureAssets**, edite os objetos de decoração e os modelos existentes.
- Em **EditableLandmarks**, selecione um maciço, muralha ou portão. Use as ferramentas de mover, girar e escala. No Inspector, **Form** escolhe o tipo, **Dimensions** define as dimensões em metros e **Variation** altera a forma da rocha.
- Em **EditableLakeMarkers**, mova os marcadores da cachoeira, portal, alavanca, golem, ilhota e estela. São pontos de origem. A geometria desses elementos é montada ao iniciar o jogo. A rotação dos marcadores não altera a orientação dos modelos.

Salve a cena com Ctrl+S e execute para conferir. Os obstáculos do acampamento são calculados a partir dos marcos ao iniciar. Mantenha os pontos interativos em água navegável e próximos das respectivas rotas. O terreno, a água, os maciços distantes e a vegetação procedural continuam sendo gerados por código. As posições do terreno e da água são definidas em `scripts/world_layout.gd` e `scripts/canyon_slice.gd`.
