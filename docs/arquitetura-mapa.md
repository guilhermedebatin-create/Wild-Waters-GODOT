# Organização do mapa 1.0

`scenes/CanyonSlice.tscn` continua sendo a cena principal editável. O script
`scripts/canyon_slice.gd` coordena os sistemas e mantém os pontos de integração
com a pesca, os personagens e a interface.

Em `scripts/world/` ficam os módulos do mundo

- `terrain_profile.gd` calcula a altura usada pela malha e pela navegação.
- `terrain_builder.gd` monta a malha e o material do terreno.
- `water_builder.gd` monta a água e a textura de profundidade.
- `canyon_geometry.gd` fornece as primitivas do cânion.
- `oasis_scenery_builder.gd` monta a paisagem e a margem.
- `world_lighting.gd` configura céu, luz, clima visual e reflexos.

Os métodos de altura e construção da cena principal delegam aos módulos.
Isso preserva os callbacks usados pela pesca e pela prévia do editor.
Os objetos editáveis permanecem em `CanyonSlice.tscn`.

A câmera, a interface, as entradas e a coordenação do save ainda estão na
cena principal. Podem ser extraídas em etapas posteriores com testes próprios.
