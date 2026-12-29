# Continuar a versão 3D em outra máquina

Para o criador: abra a pasta do projeto na ferramenta de IA e cole o prompt abaixo. Ele já diz o que fazer, em que ordem e quando parar.
Diferente do [START_WITH_AI](../../START_WITH_AI.md), que serve para conhecer o projeto e termina perguntando o que fazer, este **começa a trabalhar**.

## Prompt de continuação

```text
Continue a versão 3D do jogo "Caminhos da Promessa" (Godot 4.7.2, GDScript) seguindo o plano que já
está no repositório. Não preciso que você me pergunte o que fazer: a ordem está definida.

PREPARAR
1. Rode git status. Se houver alterações locais que não são suas, pare e me avise.
2. Rode git fetch, git switch feature/3d-migration, git pull --ff-only e git merge --ff-only origin/main.
   Se algum deles falhar, pare e me mostre o erro. Não use reset, clean nem force push.
3. Leia, nesta ordem: AGENTS.md, docs/3d/CONTINUAR_3D.md, docs/3d/ROADMAP_3D.md, docs/3d/TASKS_3D.md
   e docs/3d/ARCHITECTURE_3D.md. Leia docs/ai-wiki/BIBLICAL_RULES.md antes de mexer em qualquer cena.
4. Prepare a máquina como diz docs/3d/CONTINUAR_3D.md e rode a suíte de testes inteira. Anote o
   resultado: é a sua linha de base. Se falhar antes de você mudar algo, resolva isso primeiro.

TRABALHAR
5. Pegue a primeira etapa sem marca na tabela "Ordem das etapas" de docs/3d/ROADMAP_3D.md.
6. Meça o FPS antes, implemente, rode os testes, meça depois e confira fotos no Baixo e no Médio,
   como manda a seção "Como saber que uma etapa está pronta".
7. Marque a etapa, atualize HANDOFF.md, implementation_log.md e o que mais mudou. Faça um commit por
   etapa e envie para a branch feature/3d-migration. Depois siga para a próxima etapa.

LIMITES
- No modo 3D nada pode voltar para o mapa 2D. O modo 2D continua como opção no menu.
- Mantenha o renderizador Compatibility e as metas de docs/3d/PERFORMANCE_BUDGET.md.
- O 2D manda e o 3D só mostra: não duplique regras, missões nem o tocador de cenas.
- Não mude textos bíblicos, legendas nem a ordem das cenas. Não dê rosto a personagem bíblico.
- Não edite arquivos gerados em assets/3d à mão: mude o gerador em tools/art3d.
- Não mescle nada na main e não apague branches sem eu pedir.
- Nunca diga que um teste passou sem ter rodado. Diga "não executado" quando for o caso.

Pare e me pergunte só se: a escolha mudar o visual de personagem bíblico, um efeito não couber no
desempenho nem no nível Alto, ou for preciso instalar algo que não está em docs/3d/CONTINUAR_3D.md.
Ao terminar cada etapa, me mande um resumo curto com o que mudou, os números e as fotos.
```

## Situação em 2026-12-29
| Assunto | Estado |
|---|---|
| Branch | `feature/3d-migration`, com o [PR #8](https://github.com/maicontalgatti/Caminhos-da-Promessa/pull/8) para a `main`. Continue nela mesmo depois do PR mesclado; o que vier depois pede um PR novo |
| Mapas | Os 15 em 3D: 12 regiões abertas e 3 interiores |
| Ainda em 2D | Nada. Faltam no 3D os efeitos de seis cenas (etapa 6) |
| Efeitos do ROADMAP | Nenhum começado |
| Última suíte registrada | 3140/3140 e fluxo 31/31, no computador Linux, em 2026-12-28 |
| CI do PR #8 | Commit `532f3b0`, 2026-12-29: 3126 passaram, 0 falharam; fluxo 31/31. O total difere dos 3140 do outro computador; o motivo não foi investigado |
| Suíte no computador Windows do criador | Não executada: faltava o Godot nesta pasta |
| Jogado por uma pessoa | Só o começo e trechos da rota de Canaã. As regiões novas, só em fotos e testes |

O [PR #8](https://github.com/maicontalgatti/Caminhos-da-Promessa/pull/8) leva junto a v0.7 do 2D (commit `f659e21`), que ninguém jogou por inteiro ainda (KI-27).

## Preparar a máquina
### Só para programar, testar e fotografar
1. **Godot 4.7.2 Standard** em `tools/godot/`, fora do Git ([README](../../README.md)). Um clone ou worktree novo **não** traz o Godot: foi o que fez a primeira suíte falhar no Windows. Se outra pasta do projeto na mesma máquina já tiver, copie de lá.
   - Windows: `Godot_v4.7.2-stable_win64.exe` e `Godot_v4.7.2-stable_win64_console.exe`.
   - Linux: `Godot_v4.7.2-stable_linux.x86_64`, com permissão de execução.
2. Importar duas vezes. A primeira demora, porque são 470 MB em `assets/3d/`, e mostra erros que somem na segunda.
3. Rodar a suíte.

```powershell
# Windows
$g = ".\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
& $g --headless --path . --import
& $g --headless --path . --import
.\tools\run_tests.ps1
```
```bash
# Linux
G=./tools/godot/Godot_v4.7.2-stable_linux.x86_64
$G --headless --path . --import
$G --headless --path . --import
tools/run_tests.sh
```

### Também para gerar arte
Preciso nas etapas 2 (poses, camelo), 5 (malha da água), 6 (barco, codornizes) e 7 (cidade). A etapa 1 e boa parte da 3 e da 4 são só shader e script.
Blender 4.5.18 LTS, Python com `numpy` e `Pillow`, as fontes CC0, o cache das plantas e o pacote Human Base Meshes: passo a passo em [TASKS_3D](TASKS_3D.md#continuar-em-outro-computador).
Não esqueça o `.gdignore` vazio dentro de `tools/blender/` e de `tools/art3d/cache/`.

## Comandos do dia a dia
Medição e fotos abrem uma janela do jogo e criam uma partida: aponte os dados do usuário para uma pasta descartável, para não tocar no save de ninguém.

```powershell
# Windows
$env:APPDATA = "C:\TEMP\cdp3d"; New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
& $g --path . res://tools/view3d/bench.tscn -- C:/TEMP/antes.json low,medium 1280x720 4 canaan_village
& $g --path . res://tools/view3d/play_shot.tscn -- C:/TEMP/fotos manha,tarde,noite,chuva low 1280x720 canaan_village
```
```bash
# Linux
export XDG_DATA_HOME=/tmp/cdp3d; mkdir -p "$XDG_DATA_HOME"
$G --path . res://tools/view3d/bench.tscn -- /tmp/antes.json low,medium 1280x720 4 canaan_village
$G --path . res://tools/view3d/play_shot.tscn -- /tmp/fotos manha,tarde,noite,chuva low 1280x720 canaan_village
```
- `bench`: arquivo de saída, níveis, tamanho da janela, segundos por ponto e região. Níveis: `potato`, `low`, `medium`, `high`, `ultra`.
- `play_shot`: pasta, momentos, nível, tamanho e região. Um momento também pode ser um ponto do mapa; a lista está no começo de `tools/view3d/play_shot.gd`.
- Só uma seção da suíte: `.\tools\run_tests.ps1 -Only view3d,scenes` ou `tools/run_tests.sh view3d scenes`. Antes de cada commit, a suíte inteira.

## Onde está cada coisa
| Assunto | Arquivo |
|---|---|
| Liga o 3D ao mapa 2D, espelha pessoas e objetos | `scripts/view3d/view3d.gd` |
| Sol, céu, neblina, tempo | `scripts/view3d/sky_light.gd` |
| Partículas, fogo, fumaça, chuva | `scripts/view3d/effects3d.gd` |
| Corpos e animações | `scripts/view3d/actor3d.gd` |
| Câmera | `scripts/view3d/camera_rig3d.gd` |
| Níveis gráficos | `scripts/view3d/graphics3d.gd` |
| Contas de luz comuns a todos os shaders | `scripts/view3d/shaders/common.gdshaderinc` |
| Cenas dirigidas no 2D | `scripts/world/scene_director.gd`, `scripts/world/scene_actor.gd`, `scripts/world/scene_fx.gd` |
| Roteiro das cenas | `data/scenes/` |
| Geradores de arte | `tools/art3d/` |
| Testes do 3D | `tests/view3d_tests.gd` |

## Se algo der errado
| Sintoma | Causa provável |
|---|---|
| "Godot não encontrado" | Falta o Godot em `tools/godot/` |
| Importação para no meio | Falta `.gdignore` em `tools/blender/` ou em `tools/art3d/cache/` |
| Teste diz que o cenário não foi gerado do mapa atual | O mapa 2D mudou; refazer a região ([passos](ARCHITECTURE_3D.md#refazer-a-arte)) |
| Tela preta ou rosa depois de mexer em shader | Variável `v3_` nova sem declaração em `project.godot`, ou só um dos dois caminhos (`*_fast`) ajustado |
| Peça some ao importar | Nome de nó terminado em `_wheel`: o Godot o trata como roda de veículo |
| Cor lavada | Conta feita fora do espaço linear; ver "Luz e cor" em [ARCHITECTURE_3D](ARCHITECTURE_3D.md#luz-e-cor) |
