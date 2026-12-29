# Arquitetura da versão 3D

## Ideia central
O mapa 2D (`GameMap`) roda com o desenho desligado e continua dono de tudo o que é regra. `View3D` lê as posições e os
estados dele a cada quadro e mostra em 3D, com **16 px = 1 m** (x → x, y → z). Entrada do jogador vira direção relativa
à câmera e volta para o `Player` do 2D.

```
Player / NPCs / missões / relógio / clima (2D, autoritativo)
        │ posições, estados, fase do dia
        ▼
View3D ── RegionScene3D (terreno, cenário, plantas, capim)
   ├──── Actor3D (personagens e animais animados)
   ├──── SkyLight3D (sol, céu, névoa) · Effects3D (fogo, fumaça, chuva, pássaros, pegadas)
   ├──── CameraRig3D (terceira e primeira pessoa)
   └──── Overlay3D (etiqueta de interação, setas de objetivo, falas soltas)
```

| Arquivo | Papel |
|---|---|
| `scripts/view3d/view3d.gd` | Liga e desliga o 3D; espelha objetos e personagens |
| `scripts/view3d/stage3d.gd` | Cena dirigida em 3D: lê figurantes, câmera, efeitos e cor do `SceneDirector` |
| `scripts/view3d/region_scene3d.gd` | Monta a região, escolhe LOD, distribui capim e árvores distantes |
| `scripts/view3d/graphics3d.gd` | Níveis, opções e aplicação ao motor |
| `scripts/view3d/graphics_settings.gd` | Tela de opções e medição automática |
| `scripts/view3d/materials3d.gd` | Materiais compartilhados e escolha da variante de shader |
| `scripts/view3d/sky_light.gd` | Luz por fase do dia e clima |
| `scripts/view3d/perf_overlay.gd` | Painel de desempenho (F4, só em desenvolvimento) |
| `scripts/view3d/portraits3d.gd` | Retratos dos diálogos |
| `scripts/view3d/trough3d.gd` | Bebedouro do curral: nível da água por cântaro e o gesto de despejar |
| `scripts/view3d/hands3d.gd` | Gestos das mãos, em terceira e primeira pessoa: puxar a corda, beber, colher, entregar, moer, amassar, ceifar |
| `scripts/view3d/spring3d.gd` | Água da nascente da serra (poça e fio que cai) |
| `scripts/view3d/mouse_speed_row.gd` | Controle deslizante da sensibilidade do mouse (Controles e Gráficos) |

Os 15 mapas têm cenário 3D. Se um mapa novo não tiver pasta em `assets/3d/`, ele abre em 2D, com um aviso na tela na primeira visita.

## Partículas
Todas em `effects3d.gd`, um `MultiMesh` por tipo, com `puff.gdshader`. Contagem conforme `density` (opção de vegetação).
- **Fogueira:** fagulhas (mais à noite, menos com chuva) e vapor nas que têm panela; vapor também na boca do forno.
- **Passo:** pó em terra e areia secas, do viajante e dos animais a menos de 20 m da câmera. Chão molhado não levanta pó.
- **Chuva:** anel e respingo no chão e na água (`RegionScene3D.water_level`), em volta do viajante.
- **Bruma:** cartas largas nas partes mais baixas do terreno, só no começo da manhã e sem vento, chuva ou areia.

- **Feixes de luz** (`shaft.gdshader`, do Médio para cima): três por árvore, nas 14 mais próximas, de manhã e à tarde com sol; nos interiores, dois por janela, de dia. Soma direta na tela: a luz passa por `tone()` antes.

**Armadilha:** shader que escreve `POSITION` em um ramo tem de escrever em todos; foi o que escondia as pegadas.

## Água
- **Ondas:** cinco, das longas às curtas, somadas nos vértices de `open_water.gdshader`; morrem no raso e ao longe, e ribeiro não se move. `Sea3D` (`sea3d.gd`) tem a mesma tabela para quem boia, e um teste compara as duas.
- **Altura e relógio:** variável global `v3_sea`, atualizada por `Sea3D.advance()` com o vento e com `SceneFx.sea`.
- **Reflexo:** as duas águas refletem a foto do céu da fase. `SkyLight3D` manda os valores por `Materials3D.set_sky()`; água nova deve nascer de `Materials3D.small_water()`.

## Casario ao fundo
`bl_region.py -- <região> --town` grava `<pasta>_town.glb`, uma malha só, sem colisão nem sombra em tempo real, a partir de `TOWNS`. Usa o relevo já pronto, desvia de árvore, água e estrada, e não refaz o chão. Depois do primeiro `--import`, rode `copy_import.py <pasta>` e importe de novo.
- **Belém** (três regiões): 20 a 26 casas baixas e irregulares na encosta; povoado pequeno, não cidade.
- **Egito** (casa e celeiros): 90 e 74 casas de teto plano em quadras retas, na beira do deserto, poucas caiadas e algumas com cômodo no terraço. Sem templo nem pirâmide.
- Porte e forma são representação do jogo e esperam revisão histórica humana (fonte a confirmar).

## Cenas dirigidas
O `SceneDirector` toca a cena no mapa 2D escondido, e o 3D mostra (`View3D.begin_scene()` / `end_scene()`).
- **Figurantes:** cada `SceneActor` ganha corpo no mesmo quadro em que nasce. `Stage3D.CAST` diz o corpo de cada tipo; família são três e rebanho, cinco. Silhueta do 2D continua vulto: a mesma cor escura no corpo inteiro (`Actor3D.darken()`), sem rosto visível.
- **Poses:** `sit`, `kneel`, `bow`, `hand_out` e `fear` são animações de todas as pessoas (`bl_people.py`).
- **Câmera:** olha para o norte, como o 2D, a 14 m ÷ aproximação da cena; passo sem tempo é corte seco (`camera_cut`). A ação fica na metade de cima do quadro, livre da legenda. Sobe para olhar por cima de casa e muro, e as copas no caminho abrem (`v3_clouds.z`).
- **Luz:** o passo `tint` vira ganho sobre sol, céu e névoa (`SkyLight3D.set_grade()`), partindo da luz do momento.
- **Efeitos:** `View3D._tick_stage()` lê os `SceneFx` a cada quadro. Clarão e coluna são cartas de `puff.gdshader` (modos 10 e 11), desenhadas depois da água; o mais forte também ilumina o chão no lugar da segunda fogueira (`v3_fire1`, com cor e alcance em `v3_glow`). `water_walls` é `Seawall3D`, e `open_water.gdshader` abre o mesmo vão.
- **Barco e codornizes:** não são `Actor3D`. O barco é malha solta (`boat_sail` e `boat_bare`, de `bl_scene.py`), com cinco vultos iguais e sem rosto (ADR-036), assentada em quatro pontos da onda de `Sea3D`. Cada bando são 16 aves num `MultiMesh`.
- **Algo alto em cena:** coluna ou luzes no céu fazem a câmera baixar, recuar e se deslocar um pouco (`stage_up`, `stage_lean`).
- **Tinta:** entra na luz com metade da saturação e potência 1,3 (0,75 à noite); a conta exata do 2D deixava a tempestade preta.
- **Lente:** `Lens3D` põe faixas de 8% da altura em cima e embaixo, e a legenda sobe (`SceneDirector.caption_lift`, zero no 2D). O risco horizontal é carta aditiva (modo 12) sobre clarão grande e coluna. `Graphics3D.lens`, em Gráficos, desliga os dois.
- **Cajado:** malha solta (`bl_scene.py`) que acompanha a mão direita; serve às cenas, a Naama, Keren, Hadar e Gadi e ao cajado comprado na feira (um modelo só para as três peças).

## Interface no 3D
- O 2D usa tela de referência de 480×270. No 3D ela é maior (`UI_BASE` em `graphics3d.gd`: 768×432, 640×360 ou 480×270), então painéis e textos ocupam menos espaço. `View3D._take_over()` guarda e devolve os valores do 2D.
- A caixa de conversa no 3D tem no máximo 380 px de largura e a altura do conteúdo (`dialogue_box.gd`, `_fit()`); no 2D nada mudou.
- O mouse é lido em pixels da tela (`screen_relative`), não da interface: a sensação é a mesma em qualquer tamanho de janela.

## Luz e cor
Medido no Godot 4.7.2, renderer Compatibility, com cartões cinza (não é o que a documentação do motor sugere):

- texturas `source_color` **não** são convertidas para linear e a conta de luz sai em espaço de tela: 0,5 × 0,5 aparece como 0,25;
- tons quase pretos são esmagados na saída (0,05 → 0,027);
- a passada extra do **sol com sombra**, só ela, tem a saída convertida de linear para sRGB (0,25 → 0,537).

Era essa a causa da imagem lavada e amarelada. Os shaders do projeto (`scripts/view3d/shaders/common.gdshaderinc`) fazem a conta inteira:

1. `dec()` leva cada textura de cor para linear;
2. luz do céu e do chão (hemisfério) × oclusão assada com reflexo colorido, mais sol e até duas fogueiras;
3. `aerial()` soma a névoa por distância e altura;
4. `tone()` aplica a curva fílmica e a saída sRGB, já compensando o esmagamento dos pretos.

Como a curva está no shader, nenhum nível até o Médio precisa de quadro intermediário, que é caro em GPU integrada.

**Nuvens:** `cloud_sun(ponto)` devolve quanto do sol passa ali, e todo material multiplica o sol por ela nos dois caminhos. A força vem de `SkyLight3D.WEATHER` por `v3_clouds`.
Material novo que use `v3_sun` precisa fazer o mesmo, senão fica claro no meio da sombra.

### Dois caminhos de shader
| | Uma passada (`*_fast.gdshader`) | Completo |
|---|---|---|
| Níveis | Mínimo e Baixo | Médio, Alto, Ultra |
| Sol | assado por vértice (cenário) e no mapa `sun_mask.png` (chão e quem anda) | luz do motor com sombra dinâmica |
| Mapa de normais | não | sim |

O corpo é o mesmo arquivo (`*_body.gdshaderinc`), com `#define FAST`. Os dois foram comparados em quatro vistas: diferença
média de 3 a 5 níveis em 255. No Médio e no Alto a vegetação usa uma passada onde a diferença não se vê (capim nos dois;
copas no Médio).

No caminho completo a passada do sol soma `sun_pass() = linear(final com sol − final sem sol)`: o inverso exato da conversão
que o motor aplica, para o resultado ser igual ao da passada única.

## Conteúdo assado
`tools/art3d/bl_region.py` grava por vértice a luz indireta e o sol das quatro fases (manhã, dia, tarde, noite); o jogo mistura
as fases conforme o relógio. As direções do sol existem em dois lugares, `scripts/view3d/sky_light.gd` e `tools/art3d/bl_common.py`;
um teste garante que são iguais.

O chão combina quatro mapas de 1600×1200 (20 px por metro): `control.png` (terra, calçamento, secura, oclusão),
`ground.png` (cor de cada ponto e cascalho), `relief.png` (sulcos de carroça, pegadas, erosão) e `sun_mask.png`. As serras são
geradas com erosão por `tools/art3d/make_hills.py`.

## Vegetação
- Oito espécies feitas de plantas fotografadas. Perto: malha com cartas de folhagem (dois níveis de detalhe). Longe: fotos da própria planta.
- **Sem pontilhado:** a carta que ficaria na frente da câmera encolhe até sumir; a que aparece de lado também.
- **Árvore entre a câmera e o viajante:** abre inteira, copa e galhos, e fica só o tronco baixo (`tree_open()` em `common.gdshaderinc`; `Materials3D.wood()`). Não vale em primeira pessoa nem para a sombra.
- Capim em `MultiMesh` por célula de terreno, distribuído por umidade, secura e distância dos caminhos.
- Vento, e o capim que se deita sob os pés, são contas por vértice.

## Regiões abertas, água e interiores
- **Regiões abertas** (`Open` em `tools/art3d/regions.py`): Belém, Galileia, mar, deserto e Egito. O chão sai das camadas do 2D (água, praia, areia, lavoura, restolho, eira, vila) e cada classe diz o clima (`arid`, `moist`), as plantas e o relevo.
- **Água larga** (`open_water.gdshader`): a malha `water` vem no `terrain.glb`, com a profundidade em `COLOR.r` (÷ 3 m) e, em `COLOR.g`, 1 onde a água é larga (marola) e 0 em ribeiro.
- **Interiores** (`tools/art3d/bl_room.py`): paredes e teto só têm a face de dentro. De fora a câmera vê o cômodo aberto; em primeira pessoa ele é fechado. O JSON traz `"interior": true`; `SkyLight3D` apaga o sol e o céu, e a claridade da porta e das janelas está assada nos vértices.
- **Luz por estado da região:** a regra de `lighting` que vale no 2D (`GameMap.lighting_rule()`) escolhe a hora do céu 3D (`LIGHT_AT` em `view3d.gd`).
- **Multidão:** `crowd_group_a` e `crowd_group_b` viram quatro ou cinco pessoas (`CROWDS`).
- **Muro mais alto que uma pessoa:** a câmera sobe para olhar por cima (`CameraRig3D.low_walls`).

## Refazer a arte
Só é preciso se a disposição de um mapa 3D mudar no 2D ou para melhorar a arte. O exemplo é da aldeia; troque o nome da região para refazer outra. Blender portátil em `tools/blender/` (fora do Git).

```powershell
$g = ".\tools\godot\Godot_v4.7.2-stable_win64_console.exe"; $b = ".\tools\blender\blender.exe"
python tools/art3d/fetch_assets.py                                                      # baixa as fontes CC0 (só na primeira vez)
python tools/art3d/make_textures.py
& $g --headless --path . --script res://tools/art3d/export_layout.gd -- canaan_village  # lê o mapa 2D
python tools/art3d/make_hills.py canaan_village
& $b -b --factory-startup --python tools/art3d/bl_region.py -- canaan_village           # cerca de 3 min
& $b -b --factory-startup --python tools/art3d/bl_loose.py                              # objetos soltos (jarro, marco, cocho...); bl_loose2.py: os das outras regiões
& $b -b --factory-startup --python tools/art3d/bl_room.py                               # os três interiores
& $g --headless --path . --import
python tools/art3d/make_manifest.py
```
Espere o Blender terminar antes de importar: importar no meio mistura chão antigo com relevo novo.

## Uma região nova
1. Exportar a disposição: `export_layout.gd -- <região>`.
2. Descrever em `tools/art3d/regions.py` o que o mapa 2D não diz: o traçado da estrada (pontos; os cantos são arredondados), as saídas, onde o chão sobe (`swell`), os patamares (`shelves`), as clareiras planas e o jeito dos morros. Com `ground_layers = True`, as camadas `Rock`, `Camp` e `Green` do 2D viram lajedo, chão pisado e verde úmido.
3. Rodar `make_hills.py <região>`, `bl_region.py -- <região>`, `--import`, `copy_import.py <pasta>` (compressão e mipmaps iguais aos da aldeia) e `--import` de novo. Prop sem peça 3D precisa de uma função, com o mesmo nome do objeto 2D, em `tools/art3d/bl_props2.py` (fixo no cenário) e o nome em `bl_loose2.py` e `SAME_NAME` (se aparece ou some durante o jogo). Interior usa `bl_room.py -- <mapa>` no lugar de `make_hills.py` e `bl_region.py`.
4. Registrar a pasta em `REGIONS` (`scripts/view3d/view3d.gd`) e, se houver gente nova, o corpo em `bl_people.py` e as cores em `actor3d.gd`.
5. Acrescentar pontos de medição em `tools/view3d/bench.gd`. Os testes `view3d` e o autoteste do executável cobrem toda região registrada.

Depois de mexer nos geradores, refaça a aldeia numa pasta à parte (variável `ART3D_OUT`) e compare com a atual: ela não pode mudar por causa de outra região.
