# Testes

Todos os comandos rodam na raiz do projeto, em PowerShell. O Godot portátil fica em `tools/godot/`
(fora do Git; ver [README.md](../../README.md) para baixar).

```powershell
$g = ".\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
```

## Como classificar resultados (obrigatório nos relatórios)
- **Realizado e aprovado:** executado agora, saída e código de saída conferidos.
- **Realizado e reprovado:** executado, com falha (cite a mensagem).
- **Não executado:** diga por quê.
- **Resultado não verificável:** não há como conferir daqui (ex.: sensação de jogo, comportamento em outra máquina).

## Tudo de uma vez, em paralelo
```powershell
.\tools\run_tests.ps1                    # 14 seções da suíte + fluxo, validação, fábrica e sons (cerca de 1 min)
.\tools\run_tests.ps1 -Only quests,world # só o que interessa
.\tools\run_tests.ps1 -Jobs 3            # máquina mais modesta
```
Cada processo usa um `user://` próprio (APPDATA isolado). Uma seção sozinha, sem o script:
`& $g --headless --path . res://tests/test_runner.tscn -- --only=quests`.
Seções da v0.7: `quests` (jogador automático leva as dez missões novas do começo ao fim só com o que há no mapa),
`systems` (relógio, tempo, modos, laços, árvore) e `routines` (caminhos dos moradores e pastoreio nos mapas reais).
Versão 3D: `view3d` (cenário bate com o mapa 2D, viagem aldeia → estrada → Dotã → interior, juntas dos personagens, bebedouro, tamanho da interface, sensibilidade do mouse, níveis, variantes de shader, entrar e sair do 3D, primeira pessoa, save intacto). Desempenho é medido à parte: [OPTIMIZATION_REPORT](../3d/OPTIMIZATION_REPORT.md).

**Na branch do 3D, com casario e lente (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3477/3477 em 14 seções (`view3d` 638), fluxo 31/31, validação, fábrica e sons sem erros.

**Na branch do 3D, com as cenas de efeito (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3405/3405 em 14 seções (`view3d` 566), fluxo 31/31, validação, fábrica e sons sem erros.

**Na branch do 3D, com ondas e reflexo (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3357/3357 em 14 seções (`view3d` 518), fluxo 31/31, validação, fábrica e sons sem erros.

**Na branch do 3D, com feixes de luz (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3345/3345 em 14 seções (`view3d` 506), fluxo 31/31, validação, fábrica e sons sem erros.

**Na branch do 3D, com partículas e vapor (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3338/3338 em 14 seções (`view3d` 499), fluxo 31/31, validação, fábrica e sons sem erros.

**Na branch do 3D, com as cenas dirigidas (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3327/3327 em 14 seções (`view3d` 488), fluxo 31/31, validação, fábrica e sons sem erros. `view3d` agora toca e pula as 12 cenas em 3D.

**Na branch do 3D, com as nuvens (2026-12-29, Linux, `tools/run_tests.sh`):** suíte 3208/3208 em 14 seções (`view3d` 369), fluxo 31/31, validação, fábrica e sons sem erros; 35 s no total.

**Na branch do 3D, com os 15 mapas (2026-12-28, Linux, `tools/run_tests.sh`):** suíte 3192/3192 em 14 seções (`view3d` 353), fluxo 31/31, validação, fábrica e sons sem erros; 40 s no total. `view3d` agora abre cada mapa em 3D, exige modelo para tudo o que ele define e confere que as paredes 3D não trancam nada que o 2D deixa alcançar nem o caminho dos moradores às suas paradas; as pessoas andam e correm sem abrir as pernas.

**Na branch do 3D, com a trilha da serra (2026-12-28, Linux, `tools/run_tests.sh`):** suíte 2987/2987 em 14 seções (`view3d` 148), fluxo 31/31, validação, fábrica e sons sem erros; 18 s no total.

**Na branch do 3D, antes da serra (2026-12-28, Windows):** suíte 2957/2957 em 14 seções (`view3d` 118), fluxo 31/31, validação, fábrica e sons sem erros; 58 s no total.
**Último resultado (2026-12-28, Windows):** suíte 2839/2839, fluxo 31/31, validação e fábrica sem erros, 147 arquivos de som sem problemas; 55 s no total.

## Testes disponíveis

| Teste | Comando | O que cobre | Último resultado |
|---|---|---|---|
| Suíte principal | `& $g --headless --path . res://tests/test_runner.tscn` | entradas, dados, diálogos, cenas de props, catálogo, cronologia, referências e versículos, texto bíblico importado (tradução, expansão de referências, todas as referências com texto, citações em falas), política de conteúdo, missões (dados, alvos em todas as regiões, fluxo real, pistas), diário (inclui texto bíblico, categorias e Descobertas), modelo do editor, save v1/v2/v3, gameplay na cena real (movimento, prólogo, HUD, seta do objetivo, diário, apresentação com versículos), menu; e, por `tests/world_tests.gd`: regiões e entradas, viagem e volta, bolsa, coleta sem duplicação, troca com Malik (inclusive salvar no meio), 3 desfechos das famílias com save/load, missões entre regiões, missão principal de Dotã, seta para a saída e para registros não encontrados, teclas I/M/Esc, validação da fábrica; e, por `tests/audio_tests.gd`: buses e limitador, todo arquivo do manifesto existe, carrega e não está silencioso nem saturado, materiais de todos os examináveis, som de todos os itens, ambiente das 3 regiões, superfícies (pedra, terra, grama), cooldown, limite de instâncias, prioridade, conjunto fixo de players, marcos coalescidos, silêncio ao carregar e fora do jogo, sinais reais (missão, descoberta, bolsa), recusas sem som, botões automáticos (clique, hover, foco por teclado, desabilitado), diálogo, interação sem som duplo, volumes por bus com persistência e arquivo antigo, passos andando/correndo/parado/contra parede/com diário aberto, telas, pausa e salvar, troca de região com um único ambiente | 665/665 aprovados (2026-10-14, checkpoint v0.5.0; houve falhas intermitentes antes, KI-17) |
| Auditoria de áudio | `& $g --headless --path . --script res://tools/audio/audit_audio.gd` | duração, pico, RMS, saturação e DC de cada WAV em `assets/audio/` | 131 arquivos, 0 problemas (2026-10-14) |
| Fluxo pelos menus | `& $g --headless --path . --script res://tests/flow_smoke.gd` | novo jogo, pular prólogo com Esc, missão ativa, diário pela pausa, salvar, continuar sem repetir o prólogo | 17/17 aprovados (2026-10-14) |
| Validação de conteúdo | `& $g --headless --path . --script res://tools/validate_content.gd` | erros de dados e relatório de status de verificação, inclusive do texto bíblico | sem erros; 72 itens sem aprovação humana + texto BPM (220 versículos) aguardando verificação (2026-10-14, v0.4.0) |
| Fábrica | `& $g --headless --path . --script res://tools/factory.gd -- check` | catálogo, gates, referências, alvos por região, itens, conjuntos e escolhas das missões implementadas | 0 erros em 78 episódios (2026-10-14) |
| Build + autoteste do exe | `.\criar_exe_atualizado.bat` ou `powershell -ExecutionPolicy Bypass -File tools\build_windows.ps1` | importação, testes, fluxo, validação, verificação da wiki (informativa), exportação, `-- --self-test` (inclui regiões, mapas, itens, colecionáveis, missões da v0.4 e os 131 arquivos de som), boot headless e com renderização, cópia para a raiz | 2026-10-14 15:12, checkpoint v0.5.0: todas as etapas aprovadas (o build das 15:11 reprovou, KI-17) |
| Capturas de tela | `& $g --path . res://tools/screenshot/capture.tscn` e `res://tools/screenshot/capture_v04.tscn` | 21 telas da v0.2 e 10 da v0.4 (`docs/images/v04_*.png`; precisa de GPU; janela abre) | v0.4 conferidas visualmente em 2026-10-14 |
| Capturas da v0.7 | `& $g --path . res://tools/screenshot/capture_v07.tscn -- --only=maps` (ou `weather`, `scenes_a`, `scenes_b`, `ui`) | mapas, tempo, cenas e telas novas (`docs/images/v07_*.png`) | conferidas visualmente em 2026-12-28 |
| Wiki | `powershell -ExecutionPolicy Bypass -File tools\check_wiki.ps1` | arquivos obrigatórios, links, caminhos citados, campos do estado e da passagem de bastão, versão | OK em 2026-10-14; teste negativo confirmou a detecção de erros |

A saída da suíte termina em `==== N passaram, M falharam ====`; o código de saída é 0 só sem falhas.

### GitHub Actions
`.github/workflows/tests.yml` roda em todo pull request, em push na `main` e manualmente: baixa o Godot
4.7.2 oficial para Linux (conferido por SHA-512), importa o projeto duas vezes e roda suíte, fluxo,
validação, fábrica e auditoria de áudio, com permissão somente de leitura e sem segredos. Não roda o
build do exe nem a verificação da wiki (PowerShell/Windows). Resultado: ver
[Actions](https://github.com/maicontalgatti/Caminhos-da-Promessa/actions) e o [HANDOFF.md](HANDOFF.md).

## Teste manual (jogando)
Roteiro respondível (poços + Dotã): [docs/game-design/PLAYTEST_ROTEIRO.md](../game-design/PLAYTEST_ROTEIRO.md). Roteiro curto antigo: [docs/quests.md](../quests.md#manual-roteiro-sugerido-cerca-de-10-minutos). **Nenhuma resposta registrada ainda** (KNOWN_ISSUES KI-02).
Para rodar o jogo: `.\tools\godot\Godot_v4.7.2-stable_win64.exe --path .` (ou F5 no editor), ou o `CaminhosDaPromessa.exe` da raiz.

## Que teste rodar para cada mudança
| Mudança | Mínimo a rodar |
|---|---|
| Dados (`data/**`) | suíte principal + validação de conteúdo; referência bíblica nova → rodar `tools/import_scripture.gd` antes |
| Scripts de jogo ou UI | suíte principal + fluxo |
| Layout de UI | o acima + capturas (conferir as imagens) |
| Save | suíte principal (seções de save) + fluxo |
| Exportação ou entrega de versão | build completo |
| Só documentação | `tools/check_wiki.ps1` |

## Cuidados conhecidos
- À mão, rode os comandos do Godot **um de cada vez**: suíte, fluxo e capturas compartilham o diretório de save de teste. Em paralelo, só com `APPDATA` separado, como faz `tools/run_tests.ps1`.
- Erro de parse em script de teste pode deixar o Godot **travado** em vez de sair; se o comando não terminar, encerre o processo e rode com a saída completa para ver o erro.
- Os testes de gameplay passam pelo prólogo e pausam os NPCs durante o teste de movimento (um NPC que passeia pode bloquear o jogador).
- Os testes usam caminhos próprios de save e de configurações; não tocam o save nem os volumes do jogador.
- Tecla simulada em teste: `Input.parse_input_event(...)` seguido de `Input.flush_buffered_events()`; sem o flush a tecla pode chegar depois da verificação (KI-17).
- Em headless os quadros não seguem o tempo real (a animação de passos é por física; cooldowns são em milissegundos reais): testes de passos medem por tempo decorrido, não por número de quadros. O teste de corrida desliga a colisão do jogador para não esbarrar em objetos do mapa.
- Escuta: nenhum teste avalia timbre; ver "Escuta humana necessária" em [docs/audio.md](../audio.md).
- No PowerShell 5.1, `Start-Process` só preenche `ExitCode` se `$p.Handle` for acessado antes de esperar.
