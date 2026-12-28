# Versão 3D: como a migração foi feita

Versão 3D de Caminhos da Promessa, desenvolvida **em paralelo** à 2D. Não é outro jogo: é outra forma de
mostrar o mesmo. Missões, diálogos, conteúdo bíblico, diário e save são os do 2D, sem cópia nem conversão.

- **Onde:** worktree próprio, branch `feature/3d-migration`, criada de `e785c2c` (v0.7 do 2D sincronizada em 2026-12-28).
- **Situação:** a **aldeia de Canaã**, o **Caminho das Caravanas** e os **pastos de Dotã** estão em 3D, com passagem direta entre
  eles. As demais regiões, os interiores e as cenas dirigidas continuam em 2D dentro do mesmo jogo, com aviso na tela.
- Documentos: [ARCHITECTURE_3D](ARCHITECTURE_3D.md) · [PERFORMANCE_BUDGET](PERFORMANCE_BUDGET.md) ·
  [OPTIMIZATION_REPORT](OPTIMIZATION_REPORT.md) · [ASSET_MANIFEST](ASSET_MANIFEST.md) · [TASKS_3D](TASKS_3D.md)

![Antes e depois da reforma visual](../images/3d_antes_depois.jpg)

## O que não mudou
| Sistema | Como ficou |
|---|---|
| Regras, missões, diálogos, textos bíblicos | Os mesmos arquivos em `data/` e os mesmos scripts |
| Save | Mesmo formato e mesmo arquivo; a posição gravada é a do mapa 2D. Um save feito no 3D abre no 2D e vice-versa (testado) |
| Colisão, interação, rotinas, clima, relógio | Calculados pelo mapa 2D, que roda escondido |
| Opções do 2D | Intactas; as gráficas ficam em `user://graphics3d.cfg` |

Quem preferir o 2D escolhe **Gráficos → Visual → 2D**, no menu ou na pausa, no meio da partida.

## Fases
| Fase | Entrega | Estado |
|---|---|---|
| 1 | Análise do repositório, worktree e branch próprios | Feita |
| 2 | Camada de apresentação 3D sobre a simulação 2D | Feita |
| 3 | Aldeia de Canaã: terreno, casas, objetos, vegetação, personagens, animais | Feita |
| 4 | Opções gráficas, medição automática, painel de desempenho | Feita |
| 5 | Câmera em primeira pessoa (tecla V) | Feita |
| 6 | Reforma visual: luz, terreno, serras, plantas, construções, tecidos | Feita |
| 7 | Demais regiões e interiores | Em andamento: estrada e Dotã feitas ([TASKS_3D](TASKS_3D.md)) |
| 8 | Teste nas máquinas-alvo reais | Pendente |

## Sincronizar com o 2D
O 2D segue em desenvolvimento em outra pasta e ainda sem commit. `tools/sync_2d.py` traz o que mudou:

```powershell
python tools/sync_2d.py           # mostra o que mudaria
python tools/sync_2d.py --apply   # aplica
```
A pasta do 2D é só lida. A mesclagem é de três vias; conflito não é gravado, a proposta fica em `build/sync_2d/`.
Depois: reimportar (`--import`) e rodar `tools/run_tests.ps1`. Se a disposição de um mapa com 3D mudar no 2D, a seção
`view3d` dos testes falha e aponta que o cenário precisa ser refeito.

Arquivos do 2D com ganchos do 3D (manter pequenos): `scripts/player/player.gd`, `scripts/npc/npc.gd`,
`scripts/core/game.gd`, `scripts/core/settings.gd`, `scripts/ui/dialogue_box.gd`, `scripts/ui/hud.gd`,
`scripts/ui/pause_menu.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/controls_settings.gd`, `scripts/build/export_self_test.gd`, `project.godot`,
`tests/test_runner.gd` e `tools/run_tests.ps1`.

## Decisões
Numeradas à parte para não colidir com os ADRs que a sessão do 2D continua criando.

- **3D-01 — A simulação 2D manda; o 3D só mostra.** Reescrever colisão, missões e rotinas em 3D duplicaria regras e
  quebraria saves. Custo: o mapa 2D continua rodando escondido (cerca de 1,5 a 2,5 ms de CPU por quadro, junto com a camada 3D).
- **3D-02 — Renderer Compatibility mantido** (OpenGL 3.3). É o que a Intel HD 4400 suporta com folga; Forward+ exige
  Vulkan, para o qual ela não tem driver oficial no Windows.
- **3D-03 — Luz assada + um sol.** Iluminação global em tempo real está fora do alcance do hardware mínimo. O sol das
  quatro fases do dia e a luz indireta são assados por vértice; a sombra dinâmica existe do nível Médio para cima.
- **3D-04 — Iluminação linear calculada nos shaders do projeto.** Motivo e medição em
  [ARCHITECTURE_3D](ARCHITECTURE_3D.md#luz-e-cor).
- **3D-05 — Só fontes CC0** para texturas, plantas e corpo humano, sempre transformadas em derivados próprios.
