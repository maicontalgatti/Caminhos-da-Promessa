# Mapa de próximos passos da versão 3D

Escrito em 2026-12-29 para outra máquina continuar. O que já foi feito está marcado na tabela.
Para começar uma sessão nova, use o prompt de [CONTINUAR_3D](CONTINUAR_3D.md). Cuidados e pendências antigas: [TASKS_3D](TASKS_3D.md).

## O que o criador pediu (2026-12-29)
1. **No modo 3D, tudo em 3D:** nada volta para o desenho 2D no meio da partida.
2. **Os 11 efeitos de uma lista de palavras-chave** (materiais PBR, terreno fractal, vegetação procedural, partículas, cidade procedural,
   ray tracing, espectro de ondas, vapor, nuvens, raios de luz e lente anamórfica), depois de ler a avaliação de cada um: "pode fazer todas".

Interpretações do agente, ainda não confirmadas pelo criador:
- O modo 2D continua existindo como opção em Gráficos → Visual; "só 3D" vale para quem está no modo 3D.
- Os efeitos entram na versão que cabe no renderizador Compatibility. Ele não será trocado (decisão 3D-02), porque a Intel HD 4400 depende dele.

Os 15 mapas já estão em 3D (commit `6d8db2c`). Falta o que está abaixo.

## Ordem das etapas
Fazer uma por vez, na ordem, com commit no fim de cada uma. As etapas 1, 3, 4 e 5 não dependem umas das outras.

| # | Etapa | Detalhe | Situação |
|---|---|---|---|
| 1 | Nuvens em movimento com sombra no chão | B1 | [x] 2026-12-29 |
| 2 | Cenas dirigidas em 3D: base e as cenas simples | A1 a A4 | [x] 2026-12-29 |
| 3 | Partículas novas e vapor | B2, B3 | [x] 2026-12-29 |
| 4 | Raios de luz | B4 | [x] 2026-12-29 |
| 5 | Ondas e reflexo do céu na água | B5, B6 | [x] 2026-12-29 |
| 6 | Cenas com efeito: pastores, deserto, Galileia e mar | A5 | [x] 2026-12-29 |
| 7 | Cidade ao fundo e lente das cenas | B7, B8 | [x] 2026-12-29 |

## Parte A: cenas dirigidas em 3D
### Como era até a etapa 2
- `scripts/core/game.gd` ligava `scene_started` a `view3d.suspend(true)` e, em `_on_scene_finished`, chamava `suspend(false)`. `View3D.suspend()` devolvia a tela ao mapa 2D. Hoje são `begin_scene()` e `end_scene()`, e quem lê a cena é `scripts/view3d/stage3d.gd`.
- `SceneDirector` (`scripts/world/scene_director.gd`) toca os passos de `data/scenes/`: `camera`, `actor`, `move`, `pose`, `remove`, `tint`, `effect`, `caption`, `sfx`, `wait` e `player_to`.
- Ele cria no mapa 2D: `SceneActor` dentro de `World`, `SceneFx` em dois lugares e uma `Camera2D` chamada `SceneCamera`.

### Princípio
Decisão 3D-01: o 2D manda, o 3D só mostra. `SceneDirector` continua dono dos passos, das legendas, de pular com Esc e do `on_end`.
O 3D espelha os nós que ele cria, como já faz com moradores, rebanhos e multidão. **Não** criar um segundo tocador de cenas.

### A1. Modo cena no lugar da suspensão
- [x] Em `View3D`, trocar `suspend()` por um modo que mantém o 3D desenhado. Sem `_take_over(false)`, o mapa 2D segue escondido e a escala da interface não muda.
- [x] **Armadilha:** `SceneDirector` põe a luz e a coluna de fogo num `CanvasLayer` (`SceneGlow`). `CanvasLayer` não herda o `visible = false` do mapa e apareceria por cima do 3D. Esconder à parte.
- [x] **Armadilha:** a `SceneUI` das legendas foi feita para a tela de 480×270, e no 3D a interface usa outra base (`Graphics3D.ui_base()`). Conferir tamanho e posição nos três tamanhos de interface.
- [x] Primeira pessoa: durante a cena a câmera sai do corpo e volta ao modo escolhido no fim. `CameraRig3D.follow()` já faz isso quando recebe `pan`.
- [x] Atualizar o trecho "cena dirigida" de `tests/view3d_tests.gd`, que hoje exige o mapa 2D na tela.

### A2. Câmera
- [x] `View3D._pan_point()` já devolve a posição de qualquer `Camera2D` do mapa que não seja a do jogador, então a `SceneCamera` deve funcionar para a posição.
- [x] Traduzir o zoom. A cena usa `zoom` relativo ao da câmera do jogador: menor que 1 afasta, maior aproxima. Virar distância (`_dist`) e inclinação da câmera.
- [x] Passo com `time` 0 é corte seco: usar o equivalente de `snap_to()`, sem deslizar. Com `time` maior que 0 o 2D já suaviza; o amortecimento do `follow()` (`soft` 1.6) somaria atraso.
- [x] Conferir se casa, morro ou muro tapa a ação em cada cena; o ângulo de cima do 2D não tinha esse problema.

### A3. Figurantes
- [x] Em `View3D._sync()`, incluir os `SceneActor` do mapa. `_sync()` roda a cada 0,3 s (`SYNC_EVERY`): chamar também quando a cena cria ou tira alguém, para ninguém aparecer atrasado.
- [x] **Armadilha:** `Actor3D._source_facing()` lê `_facing` de quem não é `Player` nem `NPC`, e `SceneActor` guarda em `facing`. Sem ajuste, todos olham para o sul.
- [x] Escolher o corpo pelo `kind` do `SceneActor` (`family`, `camel`, `donkey`, `flock`, `sheep`, `goat`, `child`, `youth`, `elder`, `staff`, `merchant`, `boat`, `quail`, `person`).
  Um nó pode virar vários corpos: `family` são três pessoas e `flock`, cinco ovelhas. O padrão pronto é `View3D._add_crowd()` com a classe `Extra`.
- [x] `hide`: `SceneDirector._show_npcs()` muda `npc.visible`, e `_tick_actors()` já copia esse valor. Deve funcionar sem código novo; só testar.
- [x] O boneco do viajante continua na cena quando o 2D o mostra (`player_to`).
- [x] Cajado na mão: o gerador ainda não faz cajado para ninguém. Resolve também Naama, Keren e os cajados comprados na feira.

### A4. Poses e modelos
- [x] Animações novas em `tools/art3d/bl_people.py`, função `animate()`: `sit`, `kneel`, `bow`, `hand_out` e `fear`. `action(nome, quadros, função)` cria cada uma; o auxiliar `kneel(g)`, usado no gesto `gather`, já dobra o joelho.
  Poses são estados mantidos: entram uma vez e ficam, em laço ou parado, até a próxima pose.
- [x] Refazer **todas** as pessoas usadas nas cenas depois de mudar `animate()`, senão só parte delas terá as poses.
- [x] Camelo em `tools/art3d/bl_animals.py`.
- [x] (Etapa 6) Codorniz: `Effects3D.update_stage()`. A ave de `Effects3D._bird_mesh()` pode servir de base para o bando voando.
- [x] (Etapa 6) Barco que navega, balança e leva gente. `boat_moored` e `boat_far` estão presos ao cenário fixo de `tools/art3d/bl_region.py`, então não se mexem: feita como malha solta em `tools/art3d/bl_scene.py`.

### A5. Efeitos das cenas
Cada `SceneFx` (`scripts/world/scene_fx.gd`) tem `effect`, `params`, `position`, `strength` e `glow_radius`, já animados. O 3D só precisa ler.

| Efeito 2D | No 3D |
|---|---|
| `wind`, `dust`, `rain` | **Feito na etapa 2** (`Stage3D.weather()` e `dust()`). Os volumes de `scripts/view3d/effects3d.gd`. **Armadilha:** `View3D._weather()` devolve tempo limpo quando `lighting_locked` está ligado, e o passo `tint` o liga; a cena precisa mandar direto nos efeitos |
| `light_glow` | **Feito na etapa 6.** Clarão em carta aditiva e um dos dois espaços de `v3_fire0` e `v3_fire1` para iluminar o chão. Alcance de uns 7 m; os espaços são só dois |
| `pillar` | **Feito na etapa 6.** Coluna de cartas com `scripts/view3d/shaders/puff.gdshader`, nas formas `cloud`, `fire` e `cloud_fire` |
| `waves` | **Feito nas etapas 5 e 6.** A mesma força da etapa B5, lida de `SceneFx.sea`, para o mar e os barcos |
| `water_walls` | **Feito na etapa 6** (`Seawall3D`). Duas paredes de água e o fundo do mar entre elas, abrindo com `strength` de 0 a 1 |
| passo `tint` | **Feito na etapa 2:** ganho de luz no `SkyLight3D` (`set_grade`), relativo à cor do começo da cena |

### As 12 cenas
| Cena | Região | Precisa de | Etapa |
|---|---|---|---|
| `ruth_gleaning_meal` | `bethlehem_fields` | quatro vultos | 2 |
| `david_called` | `bethlehem_hills` | rebanho, ancião, jovem com cajado | 2 |
| `egypt_weeping_heard` | `egypt_granaries` | vultos, um com cajado | 2 |
| `egypt_brothers_bow` | `egypt_granaries` | poses `bow` e `kneel` | 2 |
| `egypt_years_pass` | `egypt_granaries` | família, jumento, mercador; vento | 2 |
| `joseph_caravan_departs` | `dothan` | camelo, mercador, jovem; poeira | 2 |
| `shepherds_announcement` | `bethlehem_night` | poses `fear` e `sit`; clarão | 6 |
| `shepherds_at_the_house` | `bethlehem_night` | três pastores; clarão | 6 |
| `sin_quails_dew` | `sin_desert` | codornizes, família; clarão | 6 |
| `galilee_storm_boat` | `galilee_shore` | barco; chuva, ondas, vento | 6 |
| `galilee_storm_shore` | `galilee_shore` | barco, Dalia e Tovi; chuva, ondas, vento | 6 |
| `exodus_sea_crossing` | `sea_camp` | multidão, rebanho, pose `hand_out`; coluna, vento, poeira, paredes de água | 6 |

- [x] Teste em `tests/view3d_tests.gd` (`_scenes`): as 12 cenas tocadas e puladas em 3D; ninguém sem corpo, a tela nunca volta ao 2D, e luz, câmera e figurantes são devolvidos no fim.
- [x] Na etapa 6: `boat` e `quail` não são `Actor3D`; o teste confere a malha e o bando próprios deles (`_scene_extras`).

### Conteúdo bíblico
Ler [BIBLICAL_RULES](../ai-wiki/BIBLICAL_RULES.md) antes. No 2D, os personagens bíblicos destas cenas são vultos escuros, sem rosto. No 3D, manter a mesma discrição: de longe, de costas ou em contraluz.
Dar rosto ou traje marcante a algum deles é decisão do criador, não do agente. Textos, ordem dos passos, legendas e avisos de "representação artística" não mudam.

### Outras trocas para 2D
- [ ] Conferir jogando se algo mais mostra desenho 2D no modo 3D: abertura, apresentações dos relatos e telas de ofício (`scripts/ui/craft_screen.gd` é interface, com barras desenhadas). Não foi verificado.
  Interface em 2D é normal; o que não pode é aparecer o mapa pixelado.

## Parte B: os 11 efeitos
A lista "Fora do projeto" do [PERFORMANCE_BUDGET](PERFORMANCE_BUDGET.md) continua valendo.

| Palavra-chave | Situação | Onde |
|---|---|---|
| Materiais PBR | Feito | 28 materiais com cor, relevo e rugosidade |
| Terreno fractal | Feito | `tools/art3d/make_hills.py`: ruído fractal com erosão |
| Vegetação procedural | Feito | Capim por umidade, secura e distância dos caminhos |
| Nuvens volumétricas | Adaptar | B1 |
| Simulação de partículas | Feito | B2 |
| Vapor volumétrico | Feito em cartas | B3 |
| Raios de luz | Feito em cartas | B4 |
| Espectro de ondas | Feito: cinco ondas | B5 |
| Reflexos com ray tracing | Feito: reflexo do céu | B6 |
| Cidade procedural | Adaptar | B7 |
| Lente anamórfica | Adaptar | B8 |

### B1. Nuvens em movimento com sombra no chão
**Feito em 2026-12-29.** `cloud_sun()` em `common.gdshaderinc`, força e movimento em `v3_clouds`; `TIME` no céu não pesou, então `AT_CUBEMAP_PASS` não foi preciso.
Como era: o céu é uma foto parada por fase do dia (`scripts/view3d/shaders/sky.gdshader`). O 2D já tem sombra de nuvem (`scripts/world/weather_fx.gd`, estado `clouds`); no 3D esse estado só enfraquece o sol.
- [x] **Sombra:** função em `scripts/view3d/shaders/common.gdshaderinc` que devolve de 0 a 1 conforme a posição no mundo, o vento (`v3_wind`) e o tempo. Multiplicar por ela tudo o que usa `v3_sun`: `terrain_body`, `surface_body`, `foliage_body`,
  `grass_body`, `actor_body`, `impostor`, `open_water` e `water`.
- [x] Aplicar nos **dois caminhos**: no bloco `#ifdef FAST` e dentro de `light()`. Por pixel no chão; por vértice no resto sai mais barato.
- [x] Variável global nova tem de ser declarada em `project.godot`, junto das outras `v3_`, senão o shader não compila. Valor neutro em `SkyLight3D._apply_interior()`.
- [x] Força conforme o tempo: pouca em `clear`, bastante em `clouds`, nenhuma em `rain`, `mist` e `dust` (céu já fechado) e à noite.
- [x] **Armadilha:** `SkyLight3D.update_sky()` sai cedo quando nada mudou. O deslocamento não pode ser calculado ali; usar `TIME` no shader.
- [x] **Céu:** o sol está pintado no centro da foto. Girar a foto levaria o sol junto. Distorcer só as nuvens (duas amostras alternadas que deslizam e voltam), sem mexer perto do sol nem no horizonte.
- [x] **Armadilha:** céu que usa `TIME` pode fazer o motor refazer o mapa de luz do céu a cada quadro. O jogo não usa essa luz; medir e, se pesar, desviar com `AT_CUBEMAP_PASS`.

### B2. Partículas
Padrão da casa em `scripts/view3d/effects3d.gd`: um `MultiMesh` por tipo, uma chamada de desenho, e o shader `puff.gdshader` com um `mode` por efeito (0 fumaça, 1 chama, 2 vaga-lume, 3 pegada). Em uso até o 9 (4 pó, 5 fagulha, 6 anel, 7 respingo, 8 vapor, 9 bruma); o próximo livre é o 10.
- [x] Fagulhas subindo das fogueiras acesas, mais à noite; menos com chuva.
- [x] Poeira no passo em terra seca. `Actor3D.stepped` avisa cada pé no chão, mas só o viajante está ligado (`View3D._on_step()`); ligar também rebanhos e jumentos próximos. Sem poeira com o chão molhado (`v3_wind.w`).
- [x] Respingos e anéis de chuva no chão e na água, perto da câmera.
- [x] Respeitar `Effects3D.density`, que já segue a opção de vegetação.

### B3. Vapor
- [x] Panela no fogo (`P.firepit` tem a panela a uns 0,55 m do chão), forno e bruma baixa no vale de manhã. A neblina por altura já existe em `aerial()`; aqui são cartas largas e quase transparentes.
- [x] Sumir ao chegar perto da câmera, para não encher a tela. Não ler a profundidade da cena: exige uma cópia do quadro, cara na GPU integrada.
- [x] (Etapa 6) A coluna de nuvem do Êxodo (A5) usa a mesma técnica.

### B4. Raios de luz
- [x] Feixes de cartas translúcidas entre as copas, na direção de `v3_sun_dir`, só de manhã e à tarde e com sol. Força conforme o ângulo entre a câmera e o sol.
- [x] Interiores: feixe das janelas. `tools/art3d/bl_room.py` conhece cada `window_light`.
- [x] Só do Médio para cima. O bosque já cai para 43 FPS no Baixo em 1080p, e cartas sobrepostas custam justamente ali.

### B5. Ondas
`scripts/view3d/shaders/open_water.gdshader` já soma quatro ondas, mas só na inclinação da luz: a superfície não se move.
- [x] Somar de quatro a seis ondas nos vértices, com direções e tamanhos tirados de um espectro simples (as longas mais altas e mais lentas).
- [x] Amortecer onde a água é rasa (`COLOR.r` guarda a profundidade) para não atravessar a margem. Canal e ribeiro quase não se movem (`COLOR.g` diz se a água é larga).
- [x] Força pelo vento e por `SceneFx.sea`. A malha vem de `water_object()` em `tools/art3d/bl_region.py` e pode precisar de mais divisões.
- [x] (Etapa 6) Barcos das cenas acompanham a onda: a mesma conta em GDScript para a malha solta de A4.

### B6. Reflexos na água
- [x] Refletir a foto do céu da fase no lugar da cor única. Levar `pano()` de `sky.gdshader` para `common.gdshaderinc` e passar `sky_a`, `sky_b`, `blend`, `yaw_a` e `yaw_b` ao material da água em `SkyLight3D._apply()`. Vale para `open_water` e `water` (cocho e nascente).
- [ ] Reflexo do cenário com segunda câmera: só no Ultra e só se a medição permitir. É opcional.

### B7. Cidade ao fundo
- [x] Casario gerado no Blender por regras (tamanho, altura, terraços, ruas), visto de longe, sem colisão, em uma malha só. Candidatos: Egito e Belém. O mapa jogável continua vindo do 2D.
- [x] Antes de modelar: porte e tipo das construções de cada época, com o papel de `.cursor/agents/historical-reviewer.md`. Belém é um povoado pequeno, não uma cidade.

### B8. Lente anamórfica
- [x] Só nas cenas dirigidas. Faixas escuras em cima e embaixo, com entrada suave; a legenda fica dentro da área visível.
- [x] Clarão horizontal como carta aditiva sobre as fontes fortes (coluna de fogo, clarão), e não como efeito de tela, que exigiria um quadro intermediário.
- [x] Opção para desligar em Gráficos.

## Como saber que uma etapa está pronta
1. `tools/run_tests.ps1` (Windows) ou `tools/run_tests.sh` (Linux) sem falhas. Resultado real anotado; nunca declarar teste que não rodou.
2. FPS medido **antes e depois** na mesma máquina com `tools/view3d/bench.tscn`, no Baixo e no Médio, com os números em [OPTIMIZATION_REPORT](OPTIMIZATION_REPORT.md).
   Diferença abaixo de uns 10% é ruído. Efeito que tirar o Baixo da meta sobe de nível ou sai.
3. Fotos com `tools/view3d/play_shot.tscn` em **Baixo e Médio**, que são caminhos de shader diferentes, de manhã, de dia, de tarde e à noite. Olhar as fotos, não só gerar.
4. Opção correspondente em `scripts/view3d/graphics3d.gd`, se o efeito não couber em todos os níveis.
5. A caixa da etapa marcada aqui, [HANDOFF](../ai-wiki/HANDOFF.md) e [implementation_log](../implementation_log.md) atualizados, e `tools/check_wiki.ps1` sem erros (no Linux sem PowerShell, anotar "não executado").

## Depois disso
Continuam valendo as pendências de [TASKS_3D](TASKS_3D.md), sobretudo jogar as dez experiências em 3D, exportar o executável com os 15 mapas e testar na HD 4400 e na UHD 630.
