# Histórico de implementação

## 2026-12-29 — Versão 3D: casario ao fundo e lente (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 7 (B7 e B8), a última.

### O que mudou
- `bl_region.py --town` e cinco malhas `<pasta>_town.glb`; `region_scene3d.gd` as carrega. Ver "Casario ao fundo" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md).
- `lens3d.gd`, `Graphics3D.lens`, linha "Lente de cinema nas cenas" em Gráficos e `caption_lift` no `SceneDirector` (o 2D não muda).

### Verificado
- Suíte 3477/3477 (`view3d` 638, com a legenda sempre acima da faixa nas 12 cenas), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos: as cinco regiões (Médio; celeiros e colinas no Baixo) e as cenas do mar e dos pastores no Médio.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Limites conhecidos
- Nos campos e na noite de Belém as casas do mapa tapam boa parte do povoado; ele aparece mais nas tomadas altas.
- O porte das povoações foi decidido por IA seguindo o papel de revisor histórico, sem fonte conferida: precisa de revisão humana.

### Não verificado
- A lente no nível Baixo em foto; movimento contínuo visto por uma pessoa; HD 4400 e UHD 630; 1080p; `check_wiki.ps1` (sem PowerShell).

## 2026-12-29 — Versão 3D: cenas com efeito (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 6 (A5).

### O que mudou
- `View3D._tick_stage()`, `Effects3D.update_stage()`, `Seawall3D`, `seawall.gdshader`, `v3_glow` e malhas de barco em `bl_scene.py`. Ver "Cenas dirigidas" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md).
- `data/scenes/shepherds_announcement.json`: só o parâmetro visual `height` nas luzes do céu, que o 2D ignora. Textos, legendas e ordem não mudaram.
- O anjo continua sendo só luz, e os cinco vultos do barco são iguais: ninguém é identificado.
- `play_shot.gd` e `bench.gd`: o prazo passou a contar tempo de verdade; antes, com relógio acelerado, cortava a cena. `bench.gd` mede cena inteira.

### Verificado
- Suíte 3405/3405 (`view3d` 566, com cada efeito, barco e bando, e a limpeza ao fim ou ao pular), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos: as seis cenas no Médio; travessia, tempestade na margem e pastores também no Baixo.
- FPS em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Limites conhecidos
- Na crista mais alta da tempestade a água ainda passa por uma ponta do barco por instantes.
- Os barcos parados do cenário não balançam.

### Não verificado
- Movimento contínuo visto por uma pessoa; HD 4400 e UHD 630; 1080p; `check_wiki.ps1` (sem PowerShell).

## 2026-12-29 — Versão 3D: ondas e reflexo (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 5 (B5 e B6).

### O que mudou
- `sea3d.gd`, `v3_sea`, ondas em `open_water.gdshader` e reflexo do céu nas duas águas. Ver "Água" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md). A malha gerada já tinha divisões bastantes (1 m).
- `pano()` passou de `sky.gdshader` para `common.gdshaderinc`; `untone()` é o inverso de `tone()`.
- O reflexo do cenário com segunda câmera, opcional no plano, não foi feito.

### Verificado
- Suíte 3357/3357 (`view3d` 518), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos: Galileia (Baixo e Médio, de dia; Médio à tarde e à noite), mar, ribeiro, canal egípcio e bebedouro (Médio). A saturação do reflexo foi reduzida depois das fotos do mar, do ribeiro e do bebedouro.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Limites conhecidos
- Os barcos do cenário não balançam. Na cena da tempestade a imagem está escura demais: fica para a etapa 6.

### Não verificado
- Movimento contínuo visto por uma pessoa; HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-29 — Versão 3D: feixes de luz (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 4 (B4).

### O que mudou
- `shaft.gdshader`, `Effects3D.update_shafts()`, `SkyLight3D.shaft_amount()` e `RegionScene3D.trees_near()`. Ver "Partículas" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md).
- O feixe da janela sai de `window_light` do mapa 2D; `bl_room.py` não mudou.
- `play_shot`: momento `feixes`.

### Verificado
- Suíte 3345/3345 (`view3d` 506), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos: aldeia (Médio) e Dotã (Médio e Alto), de manhã e à tarde, contra o sol e de lado; casas de Ezer e de Adina (Médio), uma delas em primeira pessoa. O Baixo não tem feixes e não foi fotografado.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Não verificado
- Movimento contínuo visto por uma pessoa; 1080p; HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-29 — Versão 3D: partículas e vapor (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 3 (B2 e B3).

### O que mudou
- `effects3d.gd` e `puff.gdshader`: fagulhas, vapor, pó do passo, anéis e respingos de chuva, bruma da manhã. Ver "Partículas" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md).
- Correção: o shader escrevia `POSITION` só no ramo das cartas em pé, e as pegadas (carta deitada) não eram desenhadas.
- `bench`: tempo e hora opcionais. `play_shot`: `particulas` e `brasa`.

### Verificado
- Suíte 3338/3338 (`view3d` 499), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos no Baixo e no Médio: aldeia (dia, noite, chuva, manhã); só no Médio, Dotã e colinas de Belém; só no Baixo, margem da Galileia.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Não verificado
- Movimento contínuo visto por uma pessoa; anéis de chuva sobre a água em foto; pó dos animais em foto; HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-29 — Versão 3D: cenas dirigidas em 3D (Claude, branch `feature/3d-migration`)

### Pedido
ROADMAP_3D, etapa 2 (A1 a A4): no modo 3D nada volta para o mapa 2D.

### O que mudou
- `View3D.suspend()` saiu; entraram `begin_scene()` e `end_scene()`. `scripts/view3d/stage3d.gd` lê o que o `SceneDirector` cria; não há segundo tocador de cenas. No 2D só foi acrescentado o sinal `camera_cut`.
- Câmera, corpos, poses, cor da luz e efeitos simples: ver "Cenas dirigidas" em [ARCHITECTURE_3D](3d/ARCHITECTURE_3D.md).
- Geradores: cinco poses em `bl_people.py` (as 15 pessoas refeitas), camelo em `bl_animals.py`, cajado em `bl_scene.py`.
- `play_shot`: `cena=`, `ui=`, `olhar1a`, `depois` e `cajado=`.

### Verificado
- Suíte 3327/3327 (`view3d` 488), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos das seis cenas no Baixo e no Médio. Legendas nos três tamanhos de interface; cena começada em primeira pessoa, que volta a ela no fim; cajado do viajante e de Naama.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Limites conhecidos
- Barco e codornizes não aparecem no 3D até a etapa 6; o teste os trata como exceção declarada.
- Em Dotã, as copas abertas deixam no chão a sombra da mata e os tocos.
- `bethlehem_hills` avisa vazamento de recursos ao fechar o jogo, com ou sem cena; não investigado.

### Não verificado
- Uma pessoa assistindo às cenas; as seis cenas da etapa 6 em foto; HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell); `tools/sync_2d.py` (esta máquina não tem a pasta do 2D).

## 2026-12-29 — Versão 3D: nuvens em movimento (Claude, branch `feature/3d-migration`)

### Pedido
Seguir o ROADMAP_3D, etapa 1. Antes, as duas pontas da branch (passada, no Linux; plano, no GitHub) foram juntadas com um merge comum.

### O que mudou
- `cloud_sun()` (`common.gdshaderinc`): mancha de sombra calculada pelo ponto no mundo e pelo tempo, sem textura. Por pixel no chão, por vértice no resto, nos dois caminhos de shader.
- Variável global nova `v3_clouds` (x = força da sombra, y = movimento do céu), zerada à noite e nos interiores.
- `WEATHER` em `sky_light.gd` ganhou a força da sombra por tempo. Com `clouds` o sol subiu de 0,55 para 0,82: a sombra agora vem das manchas, e os vãos ficam claros.
- Céu: as nuvens da foto deslizam em duas amostras alternadas; perto do sol e do horizonte a foto fica parada.
- `play_shot`: momento `nuvens`.

### Verificado
- Suíte 3208/3208 (`view3d` 369), fluxo 31/31, validação, fábrica e sons sem erros.
- Fotos no Baixo e no Médio: manhã, dia, tarde, noite e tempo nublado na aldeia; margem da Galileia. As manchas e as nuvens andam entre duas fotos; a noite não mudou.
- FPS antes e depois em [OPTIMIZATION_REPORT](3d/OPTIMIZATION_REPORT.md).

### Não verificado
- Movimento contínuo visto por uma pessoa; HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-28 — Versão 3D: passada (Claude, branch `feature/3d-migration`)

### Pedido
O criador apontou que o personagem anda abrindo as pernas.

### Causa e correção
- A perna guardava a pose aberta do modelo base (tornozelos a 34 cm, pés para fora): a cinemática só trabalhava no plano do passo. `Pose.leg()` (`bl_people.py`) agora resolve em três dimensões, com a distância à linha do meio e o giro do quadril. Passo um pouco mais curto (1,50 × perna), igual em `actor3d.gd`. Os 15 corpos foram refeitos.
- Antebraço dobrado vinha para o lado na corrida; agora vem para a frente.
- Achados nas fotos: o corpo entrava no poço (`BASE` em `view3d.gd`) e a grade de caminhos dos moradores ignorava as paredes 3D ao trocar de 2D para 3D na partida (`LivingWorld.rebuild_nav`).

### Verificado
- Suíte 3192/3192, fluxo 31/31. O teste da passada foi visto falhar com os corpos antigos. Fotos no jogo, de costas, de frente e no poço.

### Não verificado
- Movimento contínuo visto por uma pessoa; executável; `check_wiki.ps1` (sem PowerShell).

## 2026-12-28 — Versão 3D: gestos das mãos e todos os mapas (Claude, branch `feature/3d-migration`)

### Pedido
O criador jogou o começo no 3D, aprovou e pediu todos os mapas na mesma mecânica, com animação das mãos nas interações, em terceira e primeira pessoa.

### Entregue
- Gestos (`scripts/view3d/hands3d.gd`): corda do poço, beber, colher, entregar e receber, aquecer-se, moer, amassar, ceifar, olhar ao longe.
- Oito regiões abertas (`Open` em `tools/art3d/regions.py`), cerca de 70 peças novas (`bl_props2.py`, `bl_loose2.py`), quatro animais, Hapu e Shai.
- Três interiores (`tools/art3d/bl_room.py`), água larga (`open_water.gdshader`), multidão, luz por estado da região, câmera que sobe sobre muro alto.
- Fotos: `play_shot` aceita `olhos=x:z:giro[:hora]` e fecha os cartões de descoberta. Pontos de medição das regiões novas em `bench.gd`.

### Problemas corrigidos
- O Godot importa nó terminado em `_wheel` como roda de veículo: o torno do oleiro sumia. A malha chama-se `potter_table`.
- Pórtico egípcio sem forro (via-se o céu entre a viga e a parede) e emendas abertas no muro de tijolo.

### Verificado
- Suíte 3140/3140, fluxo 31/31, validação, fábrica e sons sem erros. Fotos no Médio de todos os mapas; no Baixo, da tenda, da Galileia, do deserto e das colinas de Belém.
- Geradores alterados não mudam as regiões antigas: serras da aldeia, da estrada, de Dotã e da serra, e o cenário de Dotã, saíram idênticos com o gerador antigo e o novo.

### Não verificado
- Regiões novas jogadas por uma pessoa; rotinas dos moradores entre as paredes 3D; Baixo nos demais mapas; 1080p e outros níveis; executável; Intel HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-28 — Versão 3D: trilha da serra (Claude, branch `feature/3d-migration`)

### Pedido
Preparar o projeto em outro computador (Linux) e continuar a versão 3D a partir de `docs/3d/TASKS_3D.md`.

### Entregue
- `tools/art3d/regions.py` (`Ridge`), `bl_region.py` (lajedo, pouso, rego e patamares) e `assets/3d/ridge/`; `view3d_layout.gd` passa a exportar `Rock`, `Camp` e `Green` (os hashes das outras três regiões não mudam).
- Peças em `bl_props.py`: crista, abrigo de pedra, cabana de ramos, esteiras, fogueira do pouso, espinheiro, nascente, mirante e ervas. `props.glb` refeito com quatro objetos a mais.
- `naama`, `lavi` e `keren` em `bl_people.py`; `hp_donkey` usa `donkey.glb`.
- `scripts/view3d/spring3d.gd`: água da nascente, com o shader do bebedouro.
- `tools/run_tests.sh`; pontos da serra em `bench.gd`; momentos `fala=` e `flag=` em `play_shot.gd`.

### Problemas encontrados e corrigidos
- `View3D._partner()` testava o tipo de um nó já liberado: erro a cada quadro quando Keren sai do mapa durante a conversa. Teste novo, visto falhar antes da correção.
- O Godot importava `tools/blender/` e `tools/art3d/cache/`, e a importação do jogo parava no meio: precisa de `.gdignore` nas duas (locais, fora do Git).
- `drystone()` deixa as pontas do muro ocas; na serra, onde se chega perto, pedras de amarração as fecham.

### Testes
- `tools/run_tests.sh`: suíte 2987/2987 em 14 seções (`view3d` 148), fluxo 31/31, validação, fábrica e sons sem erros, 18 s.
- Regiões prontas refeitas à parte com o gerador novo. Estrada e Dotã: chão, relevo, árvores e capim idênticos; muda só ruído de assamento e a cor das serras do fundo (outro sistema e outra versão das bibliotecas). Aldeia: chão e relevo idênticos; a vegetação difere, como já registrado na entrada abaixo. O jogo usa as versões originais.
- Fotos conferidas de manhã em Baixo e Médio, e à noite só no Médio. Desempenho medido em outra máquina: ver OPTIMIZATION_REPORT.

### Não verificado
- Serra jogada por uma pessoa; fotos em primeira pessoa (só medida no teste de desempenho); chuva e neblina na serra em 3D; executável; Intel HD 4400 e UHD 630; `check_wiki.ps1` (sem PowerShell).

## 2026-12-28 — Versão 3D: apontamentos do criador, estrada e Dotã (Claude, branch `feature/3d-migration`)

### Pedido
Jogando a versão 3D, o criador apontou: joelhos sem dobrar e braços para trás na corrida; sensibilidade do mouse; caixas de texto grandes demais; bebedouro que não enchia; o jogo cair para 2D ao sair da aldeia. Depois pediu para salvar tudo no Git e seguir em outro computador.

### Entregue
- `tools/art3d/bl_people.py`: passo com joelho e cotovelo no sentido certo, mãos relaxadas, gesto de despejar; cinco pessoas novas.
- `scripts/view3d/trough3d.gd`, `mouse_speed_row.gd`; caixa de conversa compacta e tamanho da interface (`graphics3d.gd`, `dialogue_box.gd`).
- Gerador de cenário por região (`tools/art3d/regions.py`, `bl_region.py`, `bl_loose.py`, `copy_import.py`); `assets/3d/road/` e `assets/3d/dothan/`.
- `tree_open()` nos shaders: árvore que tapa o viajante abre inteira, copa e galhos.
- Autoteste do executável passa a montar todas as regiões 3D.

### Problemas encontrados e corrigidos
- Legenda das falas soltas virava um painel da altura da tela (largura calculada tarde demais).
- Sacos e marco de pedras no mesmo ponto em Dotã (KI-29): separados só no 3D.

### Testes
- `tools/run_tests.ps1`: suíte 2957/2957 em 14 seções (`view3d` 118), fluxo 31/31, validação, fábrica e sons sem erros, 58 s.
- Aldeia refeita à parte com o gerador novo: chão, relevo, sombras e árvores idênticos. Arbustos e capim saem em quantidade quase igual (menos de 1% de diferença fora os arbustos do mapa, 48 e 49), mas em outros pontos, porque o sorteio mudou de sequência. O jogo usa a versão original.
- Desempenho medido na Intel UHD, uma rodada por região.

### Não verificado
- Executável com as três regiões: não exportado. Intel HD 4400 e UHD 630 reais; Linux; estrada e Dotã em 3D jogadas por uma pessoa.

## 2026-12-28 — Versão 3D: fatia vertical e reforma visual (Claude, branch `feature/3d-migration`)

### Pedido
Criar uma versão 3D em paralelo ao 2D, com aparência realista e leve o bastante para GPU integrada; câmera em primeira pessoa; depois, uma reforma visual completa do ambiente, com comparação e medição antes e depois.

### Entregue
- Camada `scripts/view3d/`, geradores em `tools/art3d/`, medição em `tools/view3d/`, recursos em `assets/3d/`, `tools/sync_2d.py`, `tests/view3d_tests.gd`.
- Aldeia de Canaã completa, cinco níveis gráficos, tela de opções com medição, primeira pessoa.
- Documentos em `docs/3d/` e licenças das fontes.

### Problemas encontrados e corrigidos
- Imagem lavada e amarelada: o renderer Compatibility faz a conta de luz em espaço de tela e converte só a passada do sol com sombra. A conta passou a ser linear, nos shaders do projeto.
- Alto e Médio ficaram mais lentos logo após a reforma (até 22% no Alto): faixa de sombra a menos, sem passada de contraste, plantas numa passada. Voltaram ao tempo de antes.
- Etiqueta de interação cobria o viajante; texto do HUD serrilhado no 3D.

### Testes
- `tools/run_tests.ps1`: suíte 2894/2894, fluxo 31/31, validação, fábrica e sons sem erros. Uma falha intermitente do 2D no pastoreio (KI-17).
- Exportação Windows de teste: autoteste OK, com o cenário 3D incluído; a janela abriu.

### Não verificado
- Intel HD 4400 e UHD 630 reais; Linux; partida jogada por uma pessoa.

## 2026-12-28 — v0.7.0: mundo vivo, modos, ofícios e quatro histórias (Claude)

### Pedido
Levar o jogo "para outro nível" em complexidade e imersão; o criador autorizou construir os seis pacotes propostos e testar depois.

### Entregue
- `data/living/` e `scripts/world/{living_world,map_nav,weather,weather_fx,ambient_life,bonds,needs,herd,herd_sheep}.gd`, `scripts/core/play_mode.gd` (ADR-033, ADR-034, ADR-037).
- Mapas novos: trilha da serra, celeiros do Egito, deserto de Sim, colinas de Belém, margem da Galileia e casa do tear.
- 10 missões, 7 cenas, 20 descobertas, 4 apresentações, 4 histórias no catálogo; 665 versículos importados do arquivo oficial.
- Mapa das Escrituras em árvore (ADR-035); cenas com chuva e ondas (ADR-036).
- `tools/run_tests.ps1`; seções `quests`, `systems` e `routines` na suíte.

### Problemas encontrados e corrigidos
- A missão do tear não começava para quem não tinha a escolha do queijo gravada: convite também no diálogo comum de Adina.
- A legenda das cenas subia a cada troca de texto (`reset_size()`): agora fica presa à base.
- A parada de chuva de Ezer caía em colisão; versão "v0.1.0" fixa no menu; Shira cumprimentava como conhecida quem abria o maná fora de ordem.

### Não verificado
- Sessão de jogo humana, escuta dos sons novos, revisão bíblica e histórica (KI-27, KI-28).

## 2026-10-16 — Configurações bugadas no menu

### Pedido
Print: título cortado, slider Vozes em 100% fora do trilho, painel apertado.

### Feito
- `_setup_settings_panel`: altura 252, `BodyScroll` com fullscreen/áudio/controles/edu.
- `audio_settings.gd`: % com 30 px, slider mín. 90×14.
- `pause_menu` Sons com scroll; asserts no `flow_smoke`.

### Verificação
Fluxo 31/31, suíte 1823/1823.

## 2026-10-16 — CR-01 nas viagens + PLAYTEST_ROTEIRO

### Pedido
Continuar backlog crítico sem NPC novo nem lote de missões.

### Feito
- Notas Gen 26:18 / 26:20 em `canaan_trough` (viagens 1 e 2).
- Roteiro respondível em `docs/game-design/PLAYTEST_ROTEIRO.md`; links em README, TESTING, KI-02, CRITICAL_REVIEW.

### Verificação
Suíte 1823/1823, `validate_content` OK; fluxo/wiki na mesma entrega.

## 2026-10-16 — Checklist joseph_dothan_road + hubs opcionais

### Pedido
Continuar backlog: aplicar checklist a uma missão Dotã (sem lote).

### Feito
- `docs/game-design/checklists/joseph_dothan_road.md`.
- Adina `pastures_hub` / Malik `find_flock` com notas Gen 37:15-17; ficção marcada.
- CR-04 e QUEST_QUALITY_CHECKLIST atualizados.

### Verificação
Suíte 1821/1821, fluxo 23/23, `validate_content` OK, `check_wiki` OK.

## 2026-10-16 — Eco de wells_reward e acordo das famílias

### Pedido
Continuar profundidade média dos poços: eco da recompensa + microconflito sem NPCs novos.

### Feito
- `canaan_village.json`: `again_cheese` / `again_declined` em Adina, Ezer e Ari; `post_hub` / `peace_*` na Adina; `turns_short` no Ari.
- Precedência: objetivo Dotã `adina_context` acima do eco.
- Testes de eco no `test_runner.gd`; CR-02 e HANDOFF atualizados.

### Verificação
Suíte 1819/1819, fluxo 23/23, `validate_content` sem erros, `check_wiki` OK.

## 2026-10-16 — Conselho de avaliação crítica e hubs dos poços

### Pedido
Missões mais profundas; agentes críticos; auditar poços; piloto de melhoria; atualizar fábrica/wiki.

### Feito
- Agentes: game-benchmark-analyst, quest-pacing-auditor, narrative-depth-reviewer, world-npc-critic, biblical-learning-reviewer, player-experience-critic.
- Docs em `docs/game-design/`; ADR-032; factory gates 2b/3b/3c/6b.
- Poços: hubs Adina/Ezer/Ari + carrying; ficção marcada; sem novos NPCs.

### Verificação
Suíte/fluxo: ver HANDOFF após execução nesta sessão.

## 2026-10-16 — Build Windows + Linux

### Pedido
Gerar versão Windows e Linux na exportação, com o SO no nome.

### Feito
- `export_presets.cfg`: Windows → `CaminhosDaPromessa-Windows.exe`; novo preset Linux → `CaminhosDaPromessa-Linux.x86_64`.
- `tools/build_export.ps1`; wrappers `build_windows.ps1` e `criar_exe_atualizado.bat`.
- Templates: extrai `windows_release_x86_64.exe` e `linux_release.x86_64`.

### Verificação
`build_export.ps1` OK: suíte 1816/1816, fluxo 23/23, autoteste Windows OK, Linux 78,4 MB na raiz (sem autoteste no Windows).

## 2026-10-16 — Novo jogo: painéis cortados na borda

### Pedido
Criador reportou Novo jogo bugado (prints: espaço e “SEU VIAJANTE” à direita; seta `>` do tom de pele invisível).

### Feito
- `_center_menu_panel` em `main_menu.gd` (grow BOTH + offsets simétricos).
- Setas de pele focáveis; hint com wrap; asserts no `flow_smoke.gd`.

### Verificação
Fluxo 23/23. Build Windows em seguida para regenerar o exe.

## 2026-10-16 — Auditoria técnica completa

Relatório completo em [auditoria-tecnica.md](auditoria-tecnica.md). Resumo:
- Ambiente: Godot 4.7.2 oficial para Linux numa cópia do commit `0e79269`; capturas com xvfb.
- Diagnóstico: 94 scripts compilam, 100 cenas instanciam, caminhos `res://`, ids de som e ações de entrada conferidos por script; boot headless sem erros; suíte original 1808/1808.
- Corrigido: a suíte apagava os saves reais (AUD-01, provado com saves plantados); botões do HUD por cima de diálogos e viagens (AUD-02); cópia do save antigo e do `.bak` sem conferência (AUD-03, provado no código original); foco na personalização (AUD-04).
- Testes extras da auditoria (não versionados): casos extremos (E repetido, Esc em diálogo, pausa 20 vezes, telas sobrepostas, viagens seguidas, borda do mapa, áudio ao trocar de região) e a missão dos poços jogada com save/load em cada objetivo (64/64).
- Pendentes na auditoria: interiores (KI-24), botão B (KI-25), referência de 11 etapas dos poços (KI-26) e jogo humano. Exe e `check_wiki.ps1` resolvidos na entrada seguinte.

## 2026-10-16 — Auditoria técnica + build Windows

### Pedido
Ler alterações, gerar exe, commit, PR e merge.

### Feito
- Correções AUD-01…04 (`slots_dir`, HUD, migração save, foco do viajante) + relatório `docs/auditoria-tecnica.md`.
- `build_windows.ps1` tolera RID leaks / `push_error` esperado e ruído de diálogo na exportação headless.
- Exe na raiz regenerado (fora do Git); autoteste e GPU OK.

### Verificação
1816/1816, fluxo 19/19, validate_content, check_wiki, build Windows completa.

## 2026-10-15 — Pacote fase 4 (branch `feature/phase4-gameplay`)

### Pedido
Continuar o backlog e commit: saves, gamepad, diário, interiores, dia/noite, personalização, ofícios.

### Feito
- Saves (3), InputBindings, diário busca+Álbum, interiores Ezer/tenda, `WorldClock`, `TravelerLook`, ofício `pottery_wheel` (`Craft`/`CraftScreen`), trocas/generosidade e saída limpa (sessões anteriores no mesmo pacote). ADR-031.

### Verificação
- Suíte 1808/1808, fluxo 18/18, validação e wiki OK. Build do exe e jogo humano: não.

## 2026-10-15 — Saída limpa, ajustes da feira, trocas e generosidade

### Pedido
- O exe não era gerado: "1 resources still in use at exit". Depois: esconder o jumento nas cenas, limitar a coleta repetida, produtos por região; em seguida trocas item por item e prata para ajudar personagens.

### Feito
- Saída: `SceneRouter.quit_game()` + `--boot-frames=N` (música do menu não fica presa ao sair).
- Coleta: `renew_seconds` (300 s) no save; estoques regionais e `specialty`; jumento some com o bloqueio `"scene"`.
- Trocas e ajuda: `has_silver` / `spend_silver` / `Market.spend`; diálogos de troca em Adina, Ezer, Yaron, Malik, Ozi, Nefer, Liora; Talia e Tova aceitam comida ou prata (descoberta `sharing_in_need`). ADR-030 revista.

### Verificação
- Build após ajustes rápidos: 1711/1711, fluxo 17/17, exe OK. Depois de trocas/ajuda: suíte 1721/1721, fluxo 17/17, `validate_content` sem erros. Sem jogo humano.

## 2026-10-15 — Feira do viajante (ADR-030)

### Pedido e decisões do criador
- Trocar itens coletáveis por dinheiro e comprar roupas, cajados e meios de locomoção. O criador escolheu **mercador no mapa** (não um botão na bolsa) e **mercadorias que reaparecem ao voltar** à região.

### Estado encontrado
- Havia um protótipo local sem commit e sem registro no HANDOFF: autoload `Market`, botão "Feira" e "Vender" na bolsa, 4 peças desenhadas como retângulos sobre o jogador, venda de pão, figos, corda e lã. Quase todos os itens do mapa eram de missão, então não havia fonte de prata. A tela não despausava o jogo ao fechar. O protótipo foi estendido (mesmas flags `market:*` e ids das 4 peças), não reescrito do zero.
- Também havia, sem commit, a tarefa da água em "A importância dos poços" (cântaro, bebedouro) e trabalho de música; não foram alterados.

### O que mudou
- Dados: categoria `trade` e 7 mercadorias em `data/items/items.json`; 24 pickups `renewable` em 6 regiões; mercadores em `data/characters` e regiões; diálogos `ozi_talk`, `nefer_talk`, `liora_talk` e opção de negociar em `yaron_talk`; `data/market/market.json` com mercadores, 12 vendas e 12 peças; sons de coleta das mercadorias em `data/audio/sfx.json`.
- Código: `Market` (vender tudo, restrição por mercador, velocidade, camadas, companheiro), `MarketScreen` (abas, rolagem, foco por teclado, despausa ao fechar), `PlayerGear` e `GearCompanion`, coleta renovável em `Pickup`/`WorldManager`/`GameMap`, ação `{"market": id}` em `DialogueDatabase` e `Game`, validação da feira em `tools/validate_content.gd`, autoteste do exe confere a feira.
- Arte: `tools/art_gen/art_market.gd` (camadas por diferença de pixels, 3 mercadores, 7 ícones); captura `tools/screenshot/capture_market.tscn`.
- A bolsa perdeu os botões "Feira" e "Vender" do protótipo; mostra a prata e o valor de venda do item.

### Verificação
- Suíte 1637/1637, fluxo 17/17, `validate_content` sem erros de dados, fábrica 0 erros, auditoria de áudio 0 problemas: executados com o Godot 4.7.2 oficial para Linux (mesmo da CI), numa cópia do projeto. Capturas com xvfb conferidas a olho: mercadores e mercadorias em chão livre nas 6 regiões, tela da feira, viajante com manto, pano de cabeça, cajado e jumento.
- Mesclado com o trabalho paralelo de outras sessões (música ADR-029, queijo de Adina): suíte 1700/1700, fluxo 17/17, validação e fábrica sem erros, áudio 140/0.
- **Não executados:** build do exe e autoteste (sem templates de exportação nesta sessão), `tools/check_wiki.ps1` (PowerShell), jogo por uma pessoa.

## 2026-10-14 — v0.1.0: fundação jogável (Fases 1–3)

### Auditoria inicial
- Pasta do projeto vazia: nenhum arquivo a preservar. Repositório git inicializado.
- Godot não instalado: baixado o executável oficial portátil **Godot 4.7.2-stable** em `tools/godot/` (fora do git).
- Python indisponível (apenas o atalho da Microsoft Store): todas as ferramentas foram escritas em GDScript.
- Fonte **Pixelify Sans** baixada do repositório oficial `google/fonts` com a licença OFL (`assets/fonts/OFL.txt`).

### Decisões técnicas
- **Stretch `canvas_items` + escala inteira** (em vez de `viewport`): arte nítida com filtro nearest e textos sem borrão em qualquer escala.
- **Renderer Compatibility**: roda em hardware modesto e permite exportar para web no futuro.
- **Arte provisória procedural** (`tools/art_gen/`): gera PNGs pixel a pixel a partir das paletas; contorno colorido automático e sombras de chão. Sem assets de terceiros.
- **Mapa gerado por ferramenta** (`build_world.gd`) e salvo como `.tscn` comum, portanto editável no editor. Após edições manuais, regenerar apenas com `-PropsOnly`.
- **Autotile próprio** (16 máscaras) para terra, grama seca e pedra: bordas orgânicas sem depender de terrains configurados à mão.
- **Interação por componente único** (`Interactable`) + seleção por proximidade/direção (`InteractionDetector`).
- **Dados separados da lógica**: personagens, regiões, diálogos e catálogo bíblico em JSON, todos validados por testes.
- **Save** JSON versionado com escrita atômica, `.bak`, sanitização e mensagens amigáveis; o caminho é configurável para os testes não tocarem o save real.

### Problemas encontrados e corrigidos
- Em `--script`, os autoloads não existem durante `_init()`, e os scripts do jogo falhavam ao compilar. Correção: o construtor passou a usar `_initialize()`.
- Na primeira captura, as manchas de grama seca e a praça apareciam como blocos quadrados. Correção: viraram camadas autotile com bordas irregulares.
- As casas tinham a porta mais baixa que um personagem. Correção: a fachada passou a ter 84 px de altura, com porta de 26 px.
- Os pássaros do fundo do menu encostavam no subtítulo, e o subtítulo da região quebrava linha. Correção: os pássaros foram reposicionados e o painel ficou mais largo.

### O que funciona (verificado)
- Menu principal: novo jogo (com confirmação se já houver save), continuar, configurações (tela cheia e volume, persistidos), créditos e sair.
- Aldeia de 60×40 tiles: praça com poço, mercado com 2 bancas, 3 casas, tenda com fogueira, forno com fumaça, curral com 3 ovelhas, olival, cinturão de árvores, pedras, arbustos e flores.
- Movimento em 8 direções com velocidade diagonal normalizada, corrida (Shift), aceleração e atrito, animação em 4 direções, câmera suave limitada ao mapa.
- Colisão com cenário, NPCs e bordas do mapa. Profundidade por ordenação Y.
- 4 moradores (passeio ou parado) e 3 ovelhas, todos configurados por JSON. O NPC se vira para o jogador ao conversar.
- 20 pontos de interação com balão "E" e verbo contextual.
- Diálogos com digitação letra a letra, retrato, escolhas, condições e flags (os moradores lembram que já conversaram).
- Pausa (Esc): continuar, salvar, salvar e voltar ao menu, salvar e sair. Fechar a janela salva automaticamente.
- Continuar restaura mapa, posição, direção e flags.

### Testes executados
- `tests/test_runner.tscn`: **68/68** verificações (entrada, dados, diálogos, cenas de objetos, catálogo bíblico, save, gameplay simulado e menu).
- `tests/flow_smoke.gd`: **9/9** verificações do fluxo real pelos menus (menu → novo jogo → pausa → salvar e voltar → continuar).
- O jogo foi aberto com renderização real (OpenGL 3.3, NVIDIA Quadro P2200) sem erros. O editor também abriu em modo headless sem erros nem avisos.
- Capturas de tela reais estão em `docs/images/`.

### O que NÃO foi testado
- **Sensação de jogo jogando de verdade**, com teclado e por uma pessoa: ritmo do movimento, conforto da câmera e legibilidade em monitores diferentes. Os testes simulam a entrada, mas não substituem uma sessão de jogo.
- Tela cheia e escalas diferentes de 3×.
- Gamepad (ainda não mapeado).
- Exportação: feita depois, ver a entrada seguinte.

### Provisório / pendências
- Toda a arte, exceto a fonte, é provisória (lista no art bible, seção 10).
- Sem áudio (nenhum asset de licença verificada foi incluído).
- Iluminação fixa (sem dia/noite).
- Os interiores das casas e as outras regiões ainda não existem; as portas e os marcos de pedra avisam isso.
- Catálogo bíblico: base dos 66 livros e 7 histórias-piloto. As referências marcadas como `ai_checked` precisam de revisão humana.
- Pontos históricos que pedem pesquisa adicional: vestuário exato da Idade do Bronze em Canaã (cores e cortes) e presença de mercados com bancas em aldeias pequenas (liberdade criativa assumida).

### Próxima atividade recomendada
Uma sessão de jogo do criador para validar escala, movimento e legibilidade.
Depois, Fase 4: transição para o interior de uma casa, ciclo dia/noite, som
ambiente e o primeiro uso de inventário (ver `roadmap.md`).

## 2026-10-14 — Exportação Windows (v0.1.0)

### O que foi feito
- `export_presets.cfg` (versionado): preset `Windows Desktop`, x86_64, release, PCK embutido, filtro `data/*.json`, ícone do projeto e metadados de versão.
- `tools/install_export_templates.ps1`: baixa os templates oficiais 4.7.2, confere o SHA-512 e extrai só os de Windows.
- `tools/build_windows.ps1`: pipeline completo (versão, templates, importação, testes, exportação, testes do .exe e log). Guia em `build_windows.md`.
- `scripts/build/export_self_test.gd`: autoteste ativado por `-- --self-test`. O `SceneRouter` só o instancia com esse argumento; o jogo normal não muda.
- `.gitignore`: `dist/` ignorado; `export_presets.cfg` deixou de ser ignorado. `tools/godot/.gdignore` impede o Godot de importar o próprio binário.

### Problemas encontrados e corrigidos
- O template release ignora `--script` (abria o menu e nunca encerrava). O autoteste passou a ser um nó ativado por argumento de usuário.
- `--log-file` gerou arquivo vazio no template. O build agora captura o stdout do .exe.
- Scripts `.ps1` com acentos precisam de UTF-8 com BOM no PowerShell 5.1.

### Verificado (build de 14/10/2026)
- Godot 4.7.2.stable.official.ed1daf0bf, com templates da mesma versão.
- Importação sem erros; testes do projeto 68/68 e de fluxo 9/9.
- `dist/windows/CaminhosDaPromessa.exe`: 104,5 MB (template de 104,2 MB e 0,3 MB de dados), sem `.pck` separado, com ícone do jogo e versão 0.1.0.0.
- Cópia isolada em `%TEMP%`, com os 22 itens do autoteste OK: os JSON de todas as pastas de `data/`, 5 personagens, 15 diálogos, 66 livros, 7 histórias, mapa com jogador e 20 interativos, e save/load em `user://` fora da pasta do .exe.
- Inicialização headless (600 quadros) e com janela (OpenGL 3.3, Quadro P2200) sem erros; código de saída 0.
- O script retorna o código 1 quando falha (testado com um caminho de Godot inválido).

### Ajuste: .exe na raiz
- O build copia o .exe para `CaminhosDaPromessa.exe` na raiz, só depois de todos os testes passarem. O atalho é `criar_exe_atualizado.bat`.
- `assets/fonts/OFL.txt` passou a ser embutido no .exe, que sozinho cumpre a licença da fonte; o autoteste confere isso.
- Verificado: build pelo .bat OK (23 itens do autoteste). Com o jogo aberto, o build falha com mensagem clara e o .exe anterior fica intacto.

### Não verificado
- Jogar o .exe exportado manualmente (interface, tela cheia, sensação).
- Execução em outra máquina, em Windows sem GPU dedicada ou com antivírus/SmartScreen; o .exe não é assinado.

## 2026-10-14 — v0.2.0: missões, contexto histórico e aprendizado bíblico

### Auditoria (Fase A)
- O que já existia e foi preservado:
  - movimento, colisão, mapa e arte;
  - diálogos por JSON com flags;
  - save versionado com `.bak`;
  - catálogo com 66 livros e 7 histórias;
  - export Windows.
- O que faltava:
  - objetivo e guia ao jogador (só havia flags soltas);
  - contexto bíblico visível durante o jogo;
  - diário;
  - cronologia;
  - registro de aprendizado.
- Decisão: sistemas novos ao lado dos existentes (autoloads `Bible`, `QuestManager`, `Discoveries`), sem reescrever diálogo, jogador ou mapa. Os diálogos só ganharam campos opcionais (`unlock`, `event`, `action`).

### O que foi feito
- **Fase B, prólogo** (`cinematic.gd`, `data/story/prologues.json`):
  - título, revelação do cenário com câmera no poço, cartão de lugar e época, contexto de Gn 26 e objetivo;
  - pode ser pulado com Esc e revisto pela pausa;
  - não repete ao carregar; saves v1 migram como "já visto".
- **Fase C, HUD** (`hud.gd`, `ui_style.gd`):
  - painel de contexto recolhível (Tab);
  - "Sua jornada" com 3 pistas por objetivo (H) e lembrete após 150 s;
  - avisos discretos, cartões de descoberta e o cartão "História explorada";
  - banner de lugar, época e referência;
  - fila que espera diálogos e cenas.
- **Fase D, descobertas**: 12 descobertas com seções tipadas, vínculos e verificação, e 3 níveis de aviso configuráveis.
- **Fase E, missões**: `QuestDatabase` e `QuestManager` por eventos (9 tipos), com objetivos retroativos e controle para debug. Missão-piloto "A importância dos poços" com Adina, poço, Ezer e a apresentação de Gn 26:12-22 em 6 passos.
- **Fase F, diário** (`journal.gd`, `journal_content.gd`): Minha jornada, Escrituras, Personagens (fictícios marcados), Lugares (identificação provável ou debatida) e Linha do tempo.
- **Fase G, ferramentas**:
  - editor de missões (plugin `addons/quest_editor`);
  - painel F3 só em debug, excluído da exportação;
  - `tools/validate_content.gd`, integrado ao build;
  - "Testar missão" via `user://debug_boot.json`.
- **Fase H, cronologia**:
  - `Chronology` sem ano zero e com intervalos, séculos e certezas;
  - 11 épocas (patriarcas e Êxodo sem ano, com hipóteses);
  - 9 acontecimentos, entre eles marcos documentados como 722/721 a.C., 587/586 a.C., 539 a.C. e 70 d.C.;
  - 14 lugares e 8 pessoas.
- **Qualidade do conteúdo**:
  - status `draft`, `pending_review`, `reference_checked` e `approved`, com revisor humano obrigatório e nomes de IA recusados;
  - canal `prototype` ou `public`;
  - `verse_counts.json` para conferir versículos.

### Problemas encontrados e corrigidos
- A fonte Pixelify Sans não tem ✓ ★ ▸ → ◆. A interface usa só `›`, `•`, `+` e `·` (glifos testados).
- O nome `log` no GameState sombreava a função global `log()`. Virou `history`, e a chave do save continua `"log"`.
- 2 Reis 25:11 não cita a Babilônia pelo nome. A referência do lugar passou para 2 Reis 24:15.
- O Tab do diário era consumido pela navegação de foco do Godot. O diário passou a tratar as teclas em `_input`.
- Capturas tiradas no meio das animações: o script de captura passou a esperar em tempo real.
- Texto do prólogo cortado na borda inferior e cartão de objetivo cobrindo o jogador: posições ajustadas e conferidas em captura.
- Teste de movimento falhava porque Ari (que passeia) parava ao lado do jogador depois do prólogo. Os NPCs ficam pausados durante esse teste; não era defeito do jogo.

### Verificado (automático, 14/10/2026)
- `test_runner`: **208/208**. Cobre:
  - cronologia e ano zero;
  - referências e contagem de versículos;
  - regra de revisor;
  - validação e vínculos das missões;
  - alvos existentes no mapa;
  - fluxo completo da missão por diálogos reais;
  - pistas;
  - diário em todas as seções;
  - editor (filtros, status, gravação);
  - save v2 e migração v1;
  - prólogo, HUD, diário e apresentação dentro da cena de jogo.
- `flow_smoke`: **17/17**. Novo jogo, prólogo pulado com Esc sem abrir a pausa, missão ativa, diário pela pausa, salvar, Continuar sem repetir o prólogo.
- `validate_content`: sem erros de dados. 63 itens ainda sem aprovação humana, todos `pending_review`, e 1 história `draft`.
- Editor do Godot em modo headless carrega o plugin sem erros. "Testar missão" conferido: o jogo de debug consome o arquivo, abre a aldeia com a missão ativa e carrega o painel F3.
- `criar_exe_atualizado` (build v0.2.0) OK. O autoteste do .exe passou a conferir:
  - missão, prólogo e descobertas empacotados;
  - painel de debug ausente e build sem modo debug;
  - missão e pistas restauradas do save.
- 18 capturas renderizadas (GPU real) em `docs/images/` e conferidas visualmente.

### Não verificado
- **Não houve playtest manual com teclado**. As interações foram simuladas por eventos de entrada nos testes e por chamadas diretas nas capturas. O roteiro manual está em `quests.md`.
- Usabilidade do editor de missões com mouse no editor gráfico: só o carregamento foi testado, além da lógica em `QuestEditorModel`.
- **Revisão humana do conteúdo bíblico e histórico**: tudo continua "Aguardando verificação". A conferência das referências foi feita pelo agente de IA e não vale como verificação.

### Próxima atividade recomendada
1. Jogar o roteiro manual de `quests.md` e ajustar o ritmo (tempo do lembrete, quantidade de cartões).
2. Revisão humana das 12 descobertas, da apresentação de Gn 26 e da cronologia, registrando o revisor.
3. Segunda missão ligada a esta (`start: quest_completed:canaan_wells`), por exemplo pastoreio e o relato de José em Dotã (Gn 37:12-17), sem misturar épocas.

## 2026-10-14 — AI Wiki: memória e continuidade para agentes de IA

### Auditoria
- Não havia `AGENTS.md`, regras do Cursor nem documentação de continuidade.
- O repositório Git não tem commits nem remoto; todos os arquivos estão não rastreados (registrado como KI-01).
- Documentação desatualizada em relação à v0.2: `roadmap.md` (fases 4–6), `game_design.md` (diário e missões como futuros) e `architecture.md` (região sem `context`). As três foram corrigidas.

### O que foi feito
- `AGENTS.md` na raiz: ponto de entrada curto com a instrução obrigatória de consultar a wiki.
- `docs/ai-wiki/`: índice com leitura progressiva e o procedimento de recuperação de contexto, além de visão geral, estado atual, mapa da arquitetura, sistemas de jogo, regras bíblicas, regras de desenvolvimento, 17 ADRs, problemas conhecidos, testes, handoff e changelog. Tudo foi conferido contra o código.
- `.cursor/rules/`: uma regra sempre ativa que aponta para `AGENTS.md`, e duas por arquivo (dados narrativos e código Godot) que apontam para as regras da wiki.
- `tools/check_wiki.ps1`, sem dependências. Verifica:
  - arquivos obrigatórios;
  - links relativos;
  - caminhos citados;
  - campos do estado e do handoff;
  - a versão contra `project.godot`;
  - aviso de desatualização por data.

  Também roda como etapa informativa de `tools/build_windows.ps1`.
- Nenhum script, cena, sprite, missão ou diálogo do jogo foi alterado.

### Verificado
- `check_wiki.ps1`: OK. O teste negativo com documento temporário detectou link quebrado, caminho inexistente, seção ausente, versão divergente e data desatualizada; também ignorou blocos de código, padrões com curinga e caminhos do `.gitignore`.
- Testes do jogo depois da tarefa: `test_runner` 208/208, `flow_smoke` 17/17 e validação sem erros de dados.
- Build com a nova etapa: todas as etapas foram aprovadas, inclusive a da wiki, até a inicialização com renderização. A cópia final para a raiz falhou porque o exe estava aberto; o anterior foi mantido.
- Teste de recuperação: um agente sem contexto, lendo só a documentação, respondeu às 12 perguntas. As lacunas que apontou foram corrigidas:
  - handoff incompleto;
  - conta dos 63 itens;
  - status `draft` do editor;
  - etapas do build.

### Não verificado
- O carregamento automático de `AGENTS.md` e de `.cursor/rules` num chat novo do Cursor (não observável de dentro da sessão que os criou).
- A recuperação por outro modelo. Foi feito só o teste de perguntas e respostas usando a própria documentação.

## 2026-10-14 — v0.2.1: orientação na missão, leitura mais suave e texto bíblico

### Pedido do criador
"Na missão inicial não tem como saber o que fazer, tudo foi testado mas não avança"; o texto está
legível mas com dificuldade e precisa ser levemente mais suave; colocar mais trechos bíblicos em vez
de só citar as referências. Escolhas do criador: fonte Lora; tradução NVI.

### Diagnóstico
- O save do criador mostrava a missão **concluída** (Adina, poço, Ezer, relato), mas com as 3 pistas
  usadas no último objetivo. O gatilho funcionava; faltava orientação, e depois da conclusão nada
  indicava que a versão tinha acabado.
- A Pixelify em corpo pequeno é áspera por desenho; ajustes de hinting e subpixel quase não mudaram
  a leitura. Além disso, o `line_spacing` padrão do Label (3) separava demais as linhas da Lora.
- A NVI é protegida (Biblica) e não havia arquivo oficial nem permissão. Decisão (ADR-016): sistema
  independente de tradução, abastecido agora pela Bíblia Portuguesa Mundial (domínio público).

### O que foi feito
- **Orientação:** `scripts/world/objective_guide.gd` (marcador e seta de borda, criado em `game.gd`);
  textos dos objetivos com quem e onde (`data/quests/canaan/canaan_wells.json`); linha no prólogo
  sobre a seta e o H; diário com "E: Ler o relato bíblico" antes do objetivo e "Rever o relato" depois;
  mensagem de fim de conteúdo no cartão de conclusão.
- **Fonte:** Lora variável (regular e itálico) com OFL; tema do `RichTextLabel` e
  `UiStyle.reading` para Labels com quebra; gerador do tema (`build_world.gd`) atualizado; licença
  embutida no exe e em `LICENSES.txt`.
- **Texto bíblico:** `tools/import_scripture.gd` (VPL do eBible.org; os códigos de livro desses
  arquivos não são USFM, ex. `MAR`, `JOH`, `NAH`, e o script confere a ordem de `books.json`);
  `data/bible/texts/bpm.json` com 196 versículos; `BibleCatalog.load_translation/verses_of/expand_reference`;
  `Bible.quote/quote_plain/cite/credit`; campo `scripture` em passos de apresentação (validado) e em
  nós de diálogo; apresentação de Gn 26 reorganizada em 7 passos (versículos + notas próprias);
  diário cita as passagens; três falas do narrador citam Gn 25:27, 26:20 e 37:25; créditos no menu;
  validador mostra o status do texto; autoteste do exe confere o texto e as licenças.
- Versão 0.2.1.

### Verificado
- `test_runner` 239/239 (31 novos), `flow_smoke` 17/17, validação sem erros de dados.
- Comparação do texto importado com o arquivo de origem (Gn 26:18, Nm 1:1, Mc 1:14, Jo 4:5).
- Capturas conferidas: apresentação com versículo, seta sobre Adina, fala com citação, diário com
  texto e crédito, prólogo, HUD com espaçamento corrigido.

### Não verificado
- Sessão de jogo humana (KI-02).
- Correspondência das referências do texto BPM conferida por uma pessoa (o texto está `pending_review`).

## 2026-10-14 — v0.4.0: expansão para RPG de aventura bíblica (várias regiões, bolsa, Mapa das Escrituras)

### Pedido do criador
"Expandir profissionalmente a estrutura que já existe", sem recriar o jogo: vários mapas com transição
e persistência, Mapa das Escrituras por épocas (M), estrada das caravanas e Dotã, categorias de missão,
diário por categoria com "Minhas descobertas", bolsa (I) com troca, colecionáveis, flags e condições
compostas, novos tipos de objetivo, HUD com região, época, referência e objetivo, save completo com
migração, validação da fábrica, quatro missões-piloto, testes, build e documentação. O que não couber
no ciclo fica explicitamente pendente.

### O que foi feito
- **Mundo:** `WorldManager` (autoload), regiões em `data/regions/`, `MapExit`/`MapArea`, `GameMap`
  instancia saídas, áreas, NPCs, examináveis e coletáveis do JSON; viagem dentro de `game.tscn` com
  escurecimento, título da região e salvamento automático (ADR-021). Mapas novos `caravan_road.tscn`
  e `dothan.tscn` gerados por `tools/art_gen/build_regions.gd`, sem tocar no mapa da aldeia.
- **Condições:** `Conditions` + `ConditionSchema` (ADR-022), usadas por diálogos, missões, saídas, NPCs e experiências.
- **Bolsa e colecionáveis:** `Inventory`, `Collectibles`, `Pickup`, `InventoryScreen` (I), ícones gerados,
  sons sintetizados (`Sfx`); efeitos de diálogo `give`/`take`/`repeatable`/`decision`/`grant_collectible`/`flags` (ADR-023).
- **Missões:** categorias, missão acompanhada, `OBJECTIVE_TYPES`, gatilhos de estado (`inventory`,
  `collection`, `condition`), alvos `examinable`/`pickup`/`area`/`exit`/`region`/`ui`, `rewards` uma vez,
  `completion.variants`, `objective_region` e seta para a saída.
- **Mapa das Escrituras:** `ScriptureMap` (M) + `data/world/experiences.json`; atlas de lugares dentro dele (ADR-024).
- **Diário:** Jornada agrupada por categoria, aba "Descobertas", registro de viagens, decisões e colecionáveis.
- **Save v3** com migração (ADR-025).
- **Conteúdo (ep_008, Gn 37:12-17):** "O caminho para Dotã" (principal), "Suprimentos para a viagem",
  "Duas famílias, uma decisão" (3 desfechos persistentes), "Registros da caravana"; 4 descobertas,
  apresentação `gen_037_search`, 8 colecionáveis, 4 personagens fictícios; texto BPM com 220 versículos.
- **Fábrica:** `FactoryCatalog.quest_world_errors` (alvos por região, itens, conjuntos, escolhas das
  variantes); ep_006 recheck histórico e status `tested`.
- **Revisões de agente aplicadas:** auditoria bíblica (B1–B12), pesquisas históricas (missões e mapas)
  e QA (Q1–Q6); registro em `production/episodes/ep_008_jose_e_seus_irmaos/review.json`.
- **Correções:** ligadura "fi" da Pixelify desligada no tema ("fibras" aparecia como "Abras"); o
  runner falha se `tests/world_tests.gd` não compilar (antes dava falso "0 falharam").
- **Autoteste do exe** ampliado para regiões, mapas, itens, colecionáveis e as missões novas.
- Versão 0.4.0.

### Problemas encontrados e corrigidos
- `ConditionSchema` recusava `choice` sem `option` e descartava diálogos; agora significa "escolha ainda não feita".
- Experiência "ativa por causa da missão" impedia registrar `experience_started`; regra restrita a `active_with_quest`.
- QA: salvar no meio da cadeia de Malik travava a missão; material descartável podia travar a entrega;
  a pedra de Dotã não reabria o relato; Rafi perguntava pelas famílias depois da decisão; a seta marcava
  registros já encontrados. Todos corrigidos com testes.

### Verificado
- `test_runner` 561/561, `flow_smoke` 17/17, validação sem erros de dados, `factory check` 0 erros.
- Build Windows com autoteste ampliado (ver HANDOFF).
- Capturas `tools/screenshot/capture_v04.tscn` (10 telas) conferidas visualmente.

### Não verificado / pendente
- Sessão de jogo humana (KI-02); revisão humana do conteúdo (72 itens).
- Rechecagem bíblica das correções em andamento no fim da sessão (ver HANDOFF).
- Não construídos: `escort_npc`, mapas do Egito e de Belém, continuação de Gn 37:18-36 (KI-13).

## 2026-10-14 — v0.5.0: efeitos sonoros

### Auditoria inicial
- O projeto não tinha nenhum arquivo de áudio nem buses além do Master. `Sfx` gerava tons em memória para
  coleta, entrega, colecionável, viagem e recusa. O volume do usuário estava em 1,0, então nada estava
  silenciado por engano: a causa da falta de som era não haver sons.

### Entregue
- **`AudioManager`** (`scripts/core/audio_manager.gd`, autoload depois do `SceneRouter`):
  - conjunto fixo de 14 players, mais 6 posicionais e 2 para o ambiente;
  - prioridade com roubo de voz, cooldown, limite de instâncias, variações sem repetição, pitch/volume aleatórios;
  - `supersedes` para o clique do mesmo gesto;
  - fila de marcos por quadro, silêncio de 0,6 s ao carregar, nada fora do jogo;
  - ambiente por região com troca de 1,4 s, camadas ocasionais e emissores presos ao mapa;
  - `shutdown()`.
- **Manifesto** `data/audio/sfx.json`: 74 ids, superfícies, materiais por diálogo/tipo, itens, ambiente.
- **Buses** em `default_bus_layout.tres`, com limitador no Master.
- **Passos:** sinal `step` em `CharacterSprite` (quadros 0 e 2), `Player._on_step` com velocidade real
  mínima, `GameMap.surface_at` pelas camadas de tiles (cache da lista de camadas).
- **Ligações:**
  - `Inventory.moved(item, delta, source)`, e o `Sfx` antigo de coleta/entrega removido de `pickup.gd` e `dialogue_manager.gd`;
  - `Interactable.interact` → `play_interaction`;
  - diário, bolsa, Mapa das Escrituras, pausa, menu inicial, cinemática e caixa de diálogo (som de texto opcional; bus Voice);
  - `game.gd` (viagem, região nova, ambiente).
- **Configurações:** `Settings` com volume e silenciar por bus, hover e som de texto, compatível com o arquivo
  antigo (`master_volume`), gravação com atraso. Painel `AudioSettingsPanel` no menu (substitui o controle
  único de volume e o aviso "Áudio ... chegam em versões futuras") e na pausa ("Sons e volume").
- **Arquivos:**
  - 131 WAV gerados por `tools/audio/generate_sfx.gd`, com a biblioteca `tools/audio/synth.gd` (filtros, Karplus-Strong, reverberação, laços com emenda);
  - auditoria `tools/audio/audit_audio.gd` e leitor `tools/audio/wav_info.gd`.
- **Testes:**
  - `tests/audio_tests.gd`, chamado pelo runner, que agora usa um arquivo de configurações próprio;
  - autoteste do exe confere manifesto, buses, os 131 arquivos e o laço do ambiente.
- **Documentação:** `docs/audio.md`; ADR-026; KI-16 e KI-17.
- Versão 0.5.0.

### Problemas encontrados e corrigidos
- DC em `amb_village_grind_1` (-0,049): passa-altas de 30 Hz em todos os sons curtos.
- Recursos de áudio "ainda em uso" ao sair (testes, fluxo e exe): `shutdown()` para players, emissores e cache, e quem encerra espera um instante.
- Testes que mediam por quadros em headless (passos de corrida, viagem) passaram a medir por tempo real. Na corrida, o jogador batia num objeto a 48 px.
- Sons do manifesto sem uso: `reward` (recompensa, coalescida com missão concluída), `objective_update` (acompanhar missão no diário), `ui_cancel` ("Não" na confirmação de novo jogo).

### Verificado
- `test_runner` 665/665 (três execuções seguidas e dentro do build); `flow_smoke` 17/17; validação sem erros
  de dados; `factory check` 0 erros; auditoria de áudio 131 arquivos, 0 problemas; build completo com
  autoteste; autoteste repetido 10 vezes no exe exportado sem recurso preso.

### Não verificado / pendente
- **Escuta humana de todos os sons** (KI-16). Nenhum teste avalia timbre.
- Música, vozes, ambiente do Egito, superfícies de areia/madeira/água nos mapas, objetos de metal.
- Uma execução do build com falha intermitente de gameplay, não reproduzida (KI-17).

## 2026-10-14 — Checkpoint no GitHub e memória dos agentes

### Entregue
- Auditoria do projeto contra o código: 3 mapas, 3 regiões, 5 missões, 8 itens, 13 autoloads, 131 WAV, 78 episódios no catálogo, 9 subagentes e 3 regras do Cursor.
- Memória:
  - `AGENTS.md` revisto;
  - `docs/ai-wiki/AI_AGENTS.md` e `docs/ai-wiki/NEW_AGENT_START_HERE.md` criados;
  - `GAME_SYSTEMS.md`, `README.md` (raiz e wiki), `CURRENT_STATE.md`, `HANDOFF.md`, `TESTING.md` e `KNOWN_ISSUES.md` atualizados.
- Segurança: varredura dos 748 arquivos versionáveis sem segredos nem dados pessoais. `.gitignore` ampliado (Cursor/MCP particulares, `.env`, chaves, logs, temporários); `.gitattributes` com binários de áudio.
- Testes: `Input.flush_buffered_events()` nas teclas simuladas (KI-17).
- Git: identidade local (nome do criador e e-mail noreply do GitHub), branch `main`, credenciais pelo `gh` só neste repositório, repositório privado criado pelo `gh`.

### Verificado
- Build 15:12: 665/665, fluxo 17/17, validação, wiki, export, autoteste, boots.
- `factory check` 0 erros; auditoria de áudio 0 problemas; 50 JSON válidos.

### Não verificado / pendente
- Build das 15:11 reprovado (4 falhas intermitentes, KI-17 em observação).
- Escuta humana dos sons (KI-16) e sessão de jogo (KI-02).

## 2026-10-14 — Publicação pública e colaboração com IA

### Entregue
- Auditoria de segurança dos 753 blobs do histórico (padrões de tokens, chaves, credenciais em URL, entropia, hexadecimais longos, metadados de PNG e WAV, dados pessoais): sem achados.
- Auditoria de direitos autorais: arte e sons gerados por código do projeto; capturas do próprio jogo; fontes OFL 1.1; texto bíblico BPM em domínio público; nenhum recurso restritivo ou de origem desconhecida. Inventário em `docs/legal/ASSET_LICENSES.md`.
- Licenças escolhidas pelo criador: `LICENSE` (MIT) e `LICENSE-ASSETS.md` (CC BY 4.0); ADR-027.
- `README.md` público; `START_WITH_AI.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md` na raiz; modelos de issue e PR; `.github/workflows/tests.yml` (Godot oficial conferido por SHA-512, `contents: read`, sem segredos) e `.github/dependabot.yml`.
- Documentação dos agentes atualizada para repositório público.

### Verificado
- Suíte 665/665, fluxo 17/17, validação sem erros, fábrica 0 erros, auditoria de áudio 0 problemas, wiki OK, links dos novos documentos.

### Não verificado / pendente
- Build do exe não refeito (nada do exe mudou). Resultado do workflow e da publicação no HANDOFF.

## 2026-10-14 — Infraestrutura: cenas dirigidas, luz por estado, experiências com destino (ADR-028)

### Entregue
- `scripts/world/scene_database.gd`, `scene_director.gd`, `scene_actor.gd`, `scene_fx.gd`, `world_schema.gd` (novos); integração em `game.gd`, `game_map.gd` (luz), `world_manager.gd` (destino, etapas, passagens), `map_exit.gd`, `scripture_map.gd` (botão e cartão de passagem), `quest_database.gd`, `dialogue_database.gd`, fábrica, `validate_content.gd`, `export_self_test.gd`.
- `data/world/experiences.json`: `travel` em `isaac_wells` e `joseph_dothan` (e `regions` em `joseph_dothan`). Nenhum conteúdo de episódio, nenhum campo novo no save.
- `tests/scene_tests.gd` + `tests/data/scenes/test_scenes.json` (fora da exportação).

### Problemas corrigidos durante a tarefa
- A chave proibida `points` (recompensa) colidia com `params.points` do `light_glow`: virou `score`.
- Erro de referência repetido pelo catálogo (início e fim do intervalo) agora aparece uma vez só nas cenas.

### Verificado
- Suíte 775/775, fluxo 17/17, validação sem erros, fábrica 0 erros em 78 episódios; autoteste (`-- --self-test`) rodado pelo editor: checagens de cenas aprovadas (as 4 falhas são as esperadas fora de um exe release).

### Não verificado / pendente
- Exe não gerado; efeitos sem avaliação visual nem captura; propostas de `production/` divergem do formato (KI-20).

## 2026-10-14 — Quatro experiências, etapa A: arte, mapas e dados de região

### Entregue
- `tools/art_gen/art_lands.gd` (novo; `generate_art.gd -- --v05-only`): atlas `lands_tiles.png`, 52 objetos de cenário, 18 folhas de personagem (17 em pé + Tamir deitado), 7 animais e 5 ícones; paletas `egito_casa`, `margem_do_mar`, `belem_campos`.
- `build_regions.gd`: caminho v0.5 (`"tileset": "lands"`) com `lands_tileset.tres` (fonte 0 Canaã, fonte 1 terras), sobreposições por retângulo/disco, muros, colisões fixas; mapas `egypt_house`, `sea_camp`, `bethlehem_fields`, `bethlehem_night`. Mapas antigos não foram refeitos.
- `data/regions/` das quatro regiões; NPCs, examináveis, itens e descobertas ficam em `_stage_b` até existirem personagens, diálogos e itens. Ambiente provisório em `data/audio/sfx.json`. `map_overview.gd` aceita regiões e `--out=`.

### Verificado
- Render dos quatro mapas por `map_overview.gd` (pasta temporária). Suíte: 805/805 na 1ª execução; na 2ª, com conteúdo da etapa B chegando em paralelo, 929 ok / 125 falhas (alvos de missões ainda em `_stage_b`, textos bíblicos e cenas). Fluxo 17/17. Validação: 41 erros, nenhum de região, mapa ou som.

## 2026-10-14 — Quatro experiências, etapa B: dados de ep_009, ep_016, ep_025 e ep_048

### Entregue
- Missões (`data/quests/egypt`, `sea`, `bethlehem`), diálogos, personagens, coleções, 5 cenas em `data/scenes/` (formato ADR-028: `player_to`, `on_end` só com `set_flags`/`unlock`/`player_to`, silhuetas `silhouette_*`), descobertas, apresentações, pessoas, lugares, itens e `data/bible/stories/four_experiences.json`; falas e textos copiados das propostas, verificação `pending_review`.
- `experiences.json`: as quatro experiências `available`, encadeadas por `requires`, com `travel`, `passage`, `stages` (José) e `entry_if` (mar); rótulo de era "Século I" → "Nos dias de Herodes".
- `bpm.json` regenerado por `import_scripture` (327 versículos). Sons trocados por ids existentes: `amb_campfire`→`interact_fire`, `amb_wind_strong`→`amb_wind_road`, `grain_beat`→`interact_wood`; `sfx_water_rush_slow` e `amb_sea_calm` omitidos.
- `tests/experience_content_tests.gd` (novo); `scene_tests.gd` e `world_tests.gd` usam uma experiência `planned` injetada.

### Verificado
- Suíte: 1093 ok / 195 falhas, todas de alvos que dependem das regiões (NPCs, examináveis e itens ainda em `_stage_b`, e o delta de Dotã). Fluxo 17/17. Validação sem erros de dados. Fábrica `check`: 0 erros em 78 episódios.

### Não verificado / pendente
- Delta de Dotã (`dothan_ridge`, `dothan_ridge_view`) não aplicado; alvos de região da etapa A; revisão das duas histórias escritas à mão (Gn 39, Rute 2); exe não gerado.

## 2026-10-14 — Quatro experiências, etapa A2: reconciliação de regiões e dados

### Entregue
- `_stage_b` promovido a `npcs`/`examinables`/`pickups` nas quatro regiões; `discoveries_on_enter` ligados. Dotã: área `dothan_ridge` e examinável `dothan_ridge_view` (visível com `experience:joseph_egypt`).
- `build_regions.gd`: variante `boundary_stone_plain` (sem o diálogo de Canaã) nos campos de Belém; potes do acampamento do mar trocados por `jar`; cenas de objeto só são regravadas quando mudam (sem troca de `unique_id`).
- `sfx.json`: som de material para os 46 novos diálogos de examináveis e para 5 itens novos (ids existentes).
- `joseph_caravan_departs`: caravana 44 px mais ao norte, fora da fileira de árvores da borda sul.
- `tools/screenshot/capture_v06.tscn` (janela, não headless): mapas inteiros com luz por estado, visão de jogo e quadros das cenas; seleção em `docs/images/v06_*.png`.

### Verificado
- Import sem erros; suíte 1481/1481; fluxo 17/17; validação sem erros de dados; fábrica `check` 0 erros em 78 episódios; áudio 131 arquivos, 0 problemas. As cinco cenas tocaram nas capturas.

### Não verificado / pendente
- Efeitos e sons de ambiente por estado (`_ambient_*_proposed` em `sea_camp` e `bethlehem_night`) não têm suporte no `GameMap`; exe não gerado; revisão bíblica das propostas segue `pending_review`.

## 2026-10-14 — v0.6.0: QA, correções, build e fechamento das quatro experiências (coordenador)

### Entregue
- QA estático (quest-qa) sem bloqueadores; correções: `wait: true` nas 12 legendas de cena que eram substituídas antes de serem lidas; `SceneDatabase.validate` recusa esse caso (2 testes novos em `scene_tests.gd`); `kindle_fire` (pastores) conclui pelo evento `bn_tamir_fire` em vez de `item_delivered dry_wood`, que já podia ter ocorrido em Dotã; `ruth_gleaning.references` = `Ruth 1:19-2:23` (botão "Ler o relato bíblico" no diário); `completion.next` de `joseph_dothan_road`, `joseph_potiphar_house`, `exodus_sea_crossing` e `ruth_gleaning` apontam a próxima experiência.
- Fábrica: `link` (missão, diálogos e apresentação principais), `audio-manifest` e estados até `tested` para ep_009, ep_016, ep_025 e ep_048; `test_report.json` em cada pacote.
- Versão 0.6.0 (`project.godot`, `export_presets.cfg`, `CHANGELOG.md`).

### Verificado
- Suíte 1482/1482; fluxo 17/17; validação sem erros; fábrica 0 erros em 78 episódios; áudio 131 arquivos, 0 problemas; build do exe 0.6.0 (108,9 MB) com autoteste OK e inicialização com GPU OK.

### Não verificado
- Sessão de jogo humana (KI-02); revisão humana do conteúdo bíblico (KI-03, KI-21).

## 2026-10-15 — Missão dos poços: tarefa da água, recompensa própria e save (Claude, Cowork)

### Entregue
- `canaan_wells`: objetivos `meet_adina` → `take_jar` → `water_trough` → `thank_adina` → `return_jar` (novo, evento `wells_jar_returned`) → `read_story`; removidos `examine_well`, `listen_ari`, `talk_ezer`.
- `canaan_village.json`: Adina pede ajuda e responde com 3 escolhas; agradecimento com aceitar/recusar o queijo (`decision wells_reward`); `return_hint`; Ezer empresta (`lend`) e recebe o cântaro (`disputes`); Ari conta a lembrança do poço com a missão ativa sem ser objetivo; o poço descreve a corda gasta na primeira coleta.
- Item `sheep_cheese` (ícone em `art_lands.gd`, gerado só ele), som `item_food`, venda na feira por 4.
- `QuestManager`: `objective_id` no estado e `realign_objectives()` ao trocar o estado; `SaveManager._sanitize_quests` preserva `objective_id`.
- Testes: `_test_quest_flow` atualizado, `_test_old_save_wells`, `_test_wells_water_save_load`; listas de eventos em `scene_tests`, `world_tests` e ferramentas de captura.

### Verificado
- Godot 4.7.2 Linux headless: suíte 1535/1535; fluxo 17/17; validação sem erros; fábrica 0 erros em 78 episódios (manifesto do ep_006 regenerado); áudio 131 arquivos, 0 problemas.

### Não verificado
- Sessão de jogo humana; revisão humana das falas novas; feira e música (alterações de outra sessão) não revisadas.

## 2026-10-15 — Música temática (Claude, Cowork)

### Entregue
- `scripts/core/music_director.gd` (criado pelo `AudioManager`, acessível como `AudioManager.music`), `scripts/core/music_rules.gd` (validação sem autoloads).
- `data/audio/music.json`: completado a partir do rascunho de uma sessão anterior (catálogo de hinos e temas próprios); `experiences` virou `quests`; novos `contexts`, `prologues`, regras de volume e intervalo; `joy_to_the_world` removido.
- `tools/audio/generate_music.gd` + `tools/audio/scores/*.json` → `assets/audio/music/*.wav` (9 faixas, mono 22,05 kHz, ~18 MB).
- Ganchos `enter_context`/`exit_context` em `cinematic.gd`, `scripture_map.gd`, `scene_director.gd`; dica do controle "Música" nas configurações.
- `tools/validate_content.gd` (seção "Música temática"), `export_self_test.gd`, `tests/music_tests.gd` + chamada em `test_runner.gd`; docs: `docs/audio.md`, ADR-029, KI-22, `ASSET_LICENSES.md`.

### Verificado
- Godot 4.7.2 Linux headless (cópia do projeto): ver resultados no HANDOFF.

### Não verificado
- Escuta humana das faixas e das melodias dos hinos (KI-22); exe Windows não gerado; `tools/check_wiki.ps1` não executado (PowerShell indisponível no ambiente).

