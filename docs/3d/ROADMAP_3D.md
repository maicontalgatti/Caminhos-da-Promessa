# Mapa de próximos passos da versão 3D

Escrito em 2026-12-29 para outra máquina continuar. Preparação do computador, cuidados e pendências antigas: [TASKS_3D](TASKS_3D.md).
**Nada deste mapa foi implementado ainda.**

## O que o criador pediu (2026-12-29)
1. **No modo 3D, tudo em 3D:** nada volta para o desenho 2D no meio da partida. O modo 2D continua existindo como opção em Gráficos → Visual.
2. **Os 11 efeitos de uma lista de palavras-chave** (materiais PBR, terreno fractal, vegetação procedural, partículas, cidade procedural,
   ray tracing, espectro de ondas, vapor, nuvens, raios de luz e lente anamórfica), depois de ler a avaliação de cada um: "pode fazer todas".

Os 15 mapas já estão em 3D (commit `6d8db2c`). Falta o que está abaixo.

## Ordem sugerida
| # | Etapa | Por quê |
|---|---|---|
| 1 | Nuvens em movimento com sombra no chão | Maior ganho visual pelo custo; vale em todas as regiões abertas |
| 2 | Cenas dirigidas em 3D | É a única parte que ainda troca para o mapa 2D |
| 3 | Partículas novas e vapor | Baratas; a etapa 2 usa poeira, vento e coluna de nuvem |
| 4 | Raios de luz | Manhã e tarde; cuidado com o bosque |
| 5 | Ondas e reflexo do céu na água | Galileia, mar, nascente e canal já têm água 3D |
| 6 | Cidade ao fundo e lente das cenas | Acabamento; a lente depende da etapa 2 |

As etapas 1, 3, 4 e 5 não dependem umas das outras.

## Parte A: cenas dirigidas em 3D
Hoje `scripts/core/game.gd` chama `view3d.suspend(true)` quando a cena começa e `suspend(false)` quando termina, e `View3D.suspend()` mostra o mapa 2D.

**Caminho sugerido**, dentro da decisão 3D-01 (o 2D manda, o 3D só mostra): `SceneDirector` continua dono dos passos, das legendas, de pular com Esc e do
`on_end`. O 3D espelha o que ele cria, como já faz com moradores e rebanhos.

- [ ] Trocar a suspensão por um modo cena: HUD escondida, controle bloqueado, mapa 2D ainda sem desenho.
- [ ] **Câmera:** seguir a posição e o zoom da `Camera2D` da cena. `View3D._pan_point()` já lê a posição dela na abertura guiada; falta traduzir o zoom em distância e altura.
- [ ] **Figurantes:** cada `SceneActor` vira um `Actor3D`. A direção do `SceneActor` está em `facing`, que `Actor3D._source_facing()` ainda não lê desse tipo.
- [ ] **Poses:** `stand`, `sit`, `kneel`, `bow`, `hand_out` e `fear` precisam de animação em `tools/art3d/bl_people.py`.
- [ ] **Modelos que faltam:** camelo, codornizes (voando e pousadas) e barco que navega e balança com gente a bordo. O `boat_far` de `tools/art3d/bl_props2.py` é cenário parado.
- [ ] **Efeitos de `scripts/world/scene_fx.gd`:** `light_glow`, `pillar`, `wind`, `dust`, `rain`, `waves` e `water_walls`.
- [ ] **Passo `tint`:** traduzir a cor do mapa em luz do `SkyLight3D`.
- [ ] **`hide`:** quem a cena esconde no 2D também some no 3D.
- [ ] Atualizar o teste de `suspend` em `tests/view3d_tests.gd` e abrir as 12 cenas em 3D nos testes: tocar, pular e conferir que o estado final é igual ao do 2D.

| Cena | Região | Precisa de |
|---|---|---|
| `joseph_caravan_departs` | `dothan` | camelo, mercador, jovem; poeira |
| `david_called` | `bethlehem_hills` | rebanho, ancião, jovem com cajado |
| `ruth_gleaning_meal` | `bethlehem_fields` | quatro vultos |
| `egypt_years_pass` | `egypt_granaries` | família, jumento, mercador; vento |
| `egypt_brothers_bow` | `egypt_granaries` | poses `bow` e `kneel` |
| `egypt_weeping_heard` | `egypt_granaries` | vultos, um com cajado |
| `shepherds_announcement` | `bethlehem_night` | poses `fear` e `sit`; clarão |
| `shepherds_at_the_house` | `bethlehem_night` | três pastores; clarão |
| `sin_quails_dew` | `sin_desert` | codornizes, família; clarão |
| `galilee_storm_boat` | `galilee_shore` | barco; chuva, ondas, vento |
| `galilee_storm_shore` | `galilee_shore` | barco, Dalia e Tovi; chuva, ondas, vento |
| `exodus_sea_crossing` | `sea_camp` | multidão, rebanho, pose `hand_out`; coluna, vento, poeira, paredes de água |

Começar por `joseph_caravan_departs` ou `ruth_gleaning_meal`, que são simples, e deixar a travessia do mar por último.

**Conteúdo bíblico:** no 2D, os personagens bíblicos destas cenas são vultos. Ler [BIBLICAL_RULES](../ai-wiki/BIBLICAL_RULES.md) antes de dar rosto ou traje
a qualquer um deles. Textos, ordem dos passos e avisos de "representação artística" não mudam.

- [ ] Conferir se mais alguma coisa troca para desenho 2D durante a partida (abertura, apresentações, telas de ofício). Não foi verificado.

## Parte B: os 11 efeitos
O 3D usa o renderizador Compatibility (decisão 3D-02) por causa da Intel HD 4400. Nele não há ray tracing nem névoa volumétrica, e a lista
"Fora do projeto" do [PERFORMANCE_BUDGET](PERFORMANCE_BUDGET.md) continua valendo. Por isso a tabela traz a versão que cabe aqui, não a literal.

| Palavra-chave | Situação | O que fazer |
|---|---|---|
| Materiais PBR | Feito | 28 materiais com cor, relevo e rugosidade |
| Terreno fractal | Feito | `tools/art3d/make_hills.py`: ruído fractal com erosão |
| Vegetação procedural | Feito | Capim por umidade, secura e distância dos caminhos |
| Nuvens volumétricas | A fazer, adaptado | B1 |
| Simulação de partículas | Ampliar | B2 |
| Vapor volumétrico | A fazer, adaptado | B3 |
| Raios de luz | A fazer, adaptado | B4 |
| Espectro de ondas | Ampliar | B5 |
| Reflexos com ray tracing | A fazer, adaptado | B6 |
| Cidade procedural | A fazer, adaptado | B7 |
| Lente anamórfica | A fazer, adaptado | B8 |

- [ ] **B1. Nuvens em movimento.** O céu é uma foto parada (`scripts/view3d/shaders/sky.gdshader`). Fazer as nuvens deslizarem devagar sem arrastar o sol, que fica no
  centro da imagem, e passar sombras largas pelo chão, pelas serras e pelas plantas, na direção de `v3_wind`. O 2D já tem sombra de nuvem
  (`scripts/world/weather_fx.gd`, estado `clouds`); no 3D esse estado só enfraquece o sol. Multiplicar o sol nos shaders por um ruído em coordenadas de mundo, nos **dois**
  caminhos (completo e `*_fast`). Desligar em interiores e à noite.
- [ ] **B2. Partículas.** Fagulhas na fogueira, poeira ao andar e correr na terra seca (e dos rebanhos), respingos e anéis de chuva no chão e na água. Seguir `scripts/view3d/effects3d.gd`:
  um `MultiMesh` por tipo. O sinal `stepped` do `Actor3D` já avisa cada passo.
- [ ] **B3. Vapor.** Cartas translúcidas com `scripts/view3d/shaders/puff.gdshader`: panela no fogo, forno e bruma baixa no vale de manhã. A mesma técnica serve para a coluna de nuvem do Êxodo (Parte A).
- [ ] **B4. Raios de luz.** Feixes translúcidos entre as copas de manhã e à tarde, e pela janela nos interiores. Do Médio para cima: o bosque já cai para 43 FPS no Baixo em 1080p.
- [ ] **B5. Ondas.** `scripts/view3d/shaders/open_water.gdshader` já soma quatro ondas curtas, mas só na inclinação da luz: a superfície não se move. Somar ondas largas nos vértices,
  com força controlada pelo clima e por `SceneFx.sea`, para a tempestade da Galileia. A malha da água pode precisar de mais divisões.
- [ ] **B6. Reflexos.** A água reflete só uma cor de céu. Refletir a foto do céu da fase, com as nuvens da B1. Reflexo do cenário com segunda câmera, só no Ultra e só se a medição permitir.
- [ ] **B7. Cidade ao fundo.** Casario gerado no Blender e visto de longe, sem colisão, onde a história comporta (Egito e Belém são os candidatos). O mapa jogável
  continua vindo do 2D. Passar pela revisão histórica antes: porte e tipo das construções de cada época.
- [ ] **B8. Lente anamórfica.** Só nas cenas dirigidas: faixas escuras em cima e embaixo e um clarão horizontal discreto. As faixas valem em todos os níveis; o clarão, no Alto e no Ultra,
  que já pagam o quadro intermediário.

## Como saber que uma etapa está pronta
1. `tools/run_tests.ps1` (Windows) ou `tools/run_tests.sh` (Linux) sem falhas.
2. FPS medido **antes e depois** na mesma máquina com `tools/view3d/bench.tscn`, no Baixo e no Médio, com os resultados em [OPTIMIZATION_REPORT](OPTIMIZATION_REPORT.md).
   Diferença abaixo de uns 10% é ruído. Efeito que tirar o Baixo da meta sobe de nível ou sai.
3. Fotos conferidas em **Baixo e Médio**, que são caminhos de shader diferentes, de manhã, de dia, de tarde e à noite.
4. Opção correspondente em `scripts/view3d/graphics3d.gd`, se o efeito não couber em todos os níveis.
5. Este mapa, [TASKS_3D](TASKS_3D.md) e o [HANDOFF](../ai-wiki/HANDOFF.md) atualizados.

## Depois disso
Continuam valendo as pendências de [TASKS_3D](TASKS_3D.md), sobretudo jogar as dez experiências em 3D, exportar o executável com os 15 mapas e testar na HD 4400 e na UHD 630.
