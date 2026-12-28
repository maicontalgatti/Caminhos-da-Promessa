# Passagem de bastão (handoff)

Descreve só a **última tarefa**. Histórico em [CHANGELOG.md](CHANGELOG.md) e em [docs/implementation_log.md](../implementation_log.md).

- **Data:** 2026-12-28
- **Responsável:** agente de IA (Claude Code), a pedido do criador
- **Versão do projeto:** 0.7.0
- **Branch:** `feature/mundo-vivo` (local, sem commit)

## Última tarefa
Seis pacotes de imersão: mundo vivo, laços e legado, caminhos abertos, modos de jogo, ofícios e novas histórias.

## Resultado
O que entrou está no [CHANGELOG.md](CHANGELOG.md); as decisões, em ADR-033 a ADR-037 ([DECISIONS.md](DECISIONS.md)).

## Testes (2026-12-28, `tools/run_tests.ps1`)
- suíte (`tests/test_runner.tscn`, 13 seções): 2839/2839;
- fluxo pelos menus: 31/31;
- `tools/validate_content.gd`: sem erros de dados;
- `tools/factory.gd -- check`: 0 erros em 78 episódios;
- `tools/audio/audit_audio.gd`: 147 arquivos (138 efeitos + 9 músicas), 0 problemas.
- Capturas em janela conferidas uma a uma: mapas, tempo, cenas, mapa em árvore, menu, ofícios.

## Builds
- `CaminhosDaPromessa-Windows.exe` na raiz (fora do Git), 114,5 MB, 2026-12-28 11:18: autoteste OK, abertura com e sem janela OK.
  Gerado com `-SkipTests`, logo depois da suíte completa aprovada no mesmo código.
- Linux: não gerado nesta entrega.

## Pendências
- Ninguém jogou a v0.7 (KI-27): ritmo, dificuldade, frequência do tempo, leitura das conversas soltas.
- Sons novos não foram ouvidos (KI-16). Conteúdo novo sem revisão humana (KI-03, KI-28).

## Cuidados
- Save continua v3; estado novo só em flags. Saves antigos entram no modo Jornada.
- Personagens bíblicos não entram em conversas soltas nem laços (o teste recusa).
- `canaan_village.tscn` não deve ser regenerado (KI-04).

## Git
Nada commitado nem enviado: o criador vai jogar antes. Além dos arquivos da entrega, há 6 `.import` de imagens antigas
que faltavam no repositório (`assets/environments/sickle.png.import` e 5 de `docs/images/playtest_fixes_*`).
A versão 3D é feita em outro worktree e lê esta pasta: não mover arquivos de lugar sem necessidade.

## Próxima ação
O criador já confirmou o vulto no barco (ADR-036) e os ecos entre épocas (ADR-033). Falta jogar um trecho em cada modo e conferir o que resta em KI-28; depois, commit e pull request quando ele pedir.

## Versão 3D (branch `feature/3d-migration`)
Frente paralela, com passagem própria em [docs/3d/TASKS_3D.md](../3d/TASKS_3D.md): **comece por lá** para continuar em outro computador.
- **Última tarefa (2026-12-28):** trilha da serra (`hill_path`) em 3D, feita no Linux.
- **Testes nesta branch:** `tools/run_tests.sh` (Linux) 2987/2987 em 14 seções, fluxo 31/31, validação, fábrica e sons sem erros.
- **Não feito:** executável com as regiões novas; serra jogada por uma pessoa; `check_wiki.ps1` (sem PowerShell nesta máquina); teste nas máquinas-alvo (HD 4400 e UHD 630).
- **Git:** tudo commitado e enviado nesta branch, com a trilha da serra, a pedido do criador, junto com o retrato da v0.7 do 2D que ela contém. A seção "Git" acima fala da pasta do 2D, que continua sem commit.
- **Próxima ação:** jogar da aldeia a Dotã, pela estrada e pela serra; depois, a próxima região ou os interiores.
