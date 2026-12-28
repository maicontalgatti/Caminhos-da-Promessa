# Tarefas da versão 3D

Também faz o papel de passagem de bastão desta frente. Atualizado em 2026-12-28.

## Continuar em outro computador
A frente 3D foi salva no Git em 2026-12-28 para seguir em outra máquina, e a continuação já foi feita no Linux (Debian 13).

1. Clonar e ir para a branch: `git clone https://github.com/maicontalgatti/Caminhos-da-Promessa.git` e `git switch feature/3d-migration`.
2. Pôr o Godot 4.7.2 em `tools/godot/` ([README](../../README.md)) e rodar `--headless --path . --import` (a primeira vez demora: são muitas texturas).
3. Conferir com `.\tools\run_tests.ps1` (cerca de 1 min) ou, no Linux, `tools/run_tests.sh`.

Isso basta para jogar, testar e exportar. **Só para gerar arte ou mapas novos** é preciso também, tudo fora do Git:
- Blender 4.5.18 LTS portátil em `tools/blender/`;
- Python 3 com `numpy` e `Pillow`;
- um arquivo vazio `.gdignore` em `tools/blender/` e outro em `tools/art3d/cache/`: sem eles o Godot tenta importar o que há lá dentro e a importação do jogo para no meio;
- as fontes CC0: `python tools/art3d/fetch_assets.py`;
- o cache das plantas, que `bl_region.py` lê: `bl_plants.py -- <planta>` para `olive_a`, `olive_b`, `oak_a`, `oak_b` e `bush_a` a `bush_d` (cerca de 1 min, quatro por vez);
- para refazer pessoas (`bl_people.py`), o pacote Human Base Meshes 1.4.1 ([ASSET_MANIFEST](ASSET_MANIFEST.md)) em `tools/art3d/cache/human/`.

O resto de `tools/art3d/cache/` é refeito pelos geradores. `bl_region.py` é o passo pesado (4 a 8 min de processador por região).

`tools/sync_2d.py` compara com um **worktree** do 2D. Em outra máquina, crie um (`git worktree add ../Caminhos-2D <branch do 2D>`) e recrie a marca
da última sincronização, que é local: `git update-ref refs/sync2d/last f659e217f6` (o commit "Retrato da v0.7 do 2D").
Em 2026-12-28 não havia nada novo no 2D para trazer.

### Próximo passo
A viagem da aldeia a Dotã está toda em 3D, pelos dois caminhos (estrada ou serra). O que mais adianta agora é **alguém jogar esse trecho inteiro**.
Depois disso, a próxima região: `bethlehem_hills` reaproveita quase tudo da serra (`rock_crest`, `ground_layers`); os interiores (tenda, casa de Ezer, casa de Adina) tiram as últimas quedas para o 2D dentro da aldeia.

## Estado
- Aldeia de Canaã, Caminho das Caravanas, trilha da serra e pastos de Dotã jogáveis em 3D, terceira e primeira pessoa, com a v0.7 do 2D sincronizada.
- O criador começou a jogar no 3D em 2026-12-28; os cinco primeiros apontamentos dele estão resolvidos (abaixo).
- Testes desta data: ver a última entrada de [implementation_log](../implementation_log.md).
- Commitado e enviado, com a trilha da serra, na branch `feature/3d-migration`. Sem pull request; nada na `main`.
- Falta exportar o executável de teste com a estrada, a serra e Dotã: o último foi gerado antes delas.

## Feito
- [x] Camada 3D sobre a simulação 2D, com volta ao 2D a qualquer momento
- [x] Cinco níveis gráficos, opções separadas e medição automática
- [x] Painel de desempenho (F4, em desenvolvimento)
- [x] Primeira pessoa (V)
- [x] Reforma visual: luz e cor, terreno, serras, vegetação, construções, tecidos
- [x] Seção `view3d` nos testes e cenário 3D no autoteste do executável
- [x] Caminho das Caravanas e Dotã em 3D, com Malik, Ozi, Rafi, Talia e Oren
- [x] Trilha da serra em 3D, com Naama, Lavi e Keren, a nascente com água, o pouso e a ovelha perdida (`herds`)
- [x] Apontamentos do criador ao jogar: joelhos e cotovelos, sensibilidade do mouse, tamanho das caixas de texto, nível da água no bebedouro, queda para o 2D ao sair da aldeia

## Falta
### Prioridade alta
- [ ] **Testar numa máquina com Intel HD 4400 (ou parecida) e numa com UHD 630.** Sem isso não dá para prometer compatibilidade.
- [ ] **Jogar no 3D do começo ao fim** da missão dos poços e a viagem até Dotã. O criador jogou só trechos até agora.
- [ ] Demais regiões em 3D (hoje em 2D): Belém, Egito, mar, deserto, Galileia.
- [ ] Interiores em 3D: tenda, casa de Ezer, casa de Adina.

### Prioridade média
- [ ] Bosque em 1080p no Baixo ainda fica em 43 FPS na UHD: juntar árvores próximas ou trocar antes pela foto.
- [ ] Rosto e mãos de perto (primeira pessoa e retratos): feições simples, sem expressão.
- [ ] Cajados comprados na feira não aparecem na mão no 3D.
- [ ] Carregar o cenário em segundo plano durante o menu (hoje 2 a 3 s ao entrar).
- [ ] Naama e Keren andam sem o cajado que têm no 2D (o gerador ainda não faz cajado para ninguém).
- [ ] Rego da nascente: continua seco depois que a missão o desentope.

### Prioridade baixa
- [ ] Tamanho do executável: ver [PERFORMANCE_BUDGET](PERFORMANCE_BUDGET.md). As texturas em 512 e em 1024 vão juntas, e cada região soma um `hills.png` de 12 MB.
- [ ] Cenas dirigidas em 3D.
- [ ] Som posicional ligado à câmera 3D.

## Cuidados
- Antes de mexer, rode `python tools/sync_2d.py`: o 2D muda quase todo dia.
- Mudou a disposição de um mapa com 3D no 2D? O teste `view3d` falha; refaça o cenário ([passos](ARCHITECTURE_3D.md#refazer-a-arte)).
- Não edite arquivos de `assets/3d/` à mão: são gerados.
- Conferir imagem em **Baixo e Médio**: são caminhos de shader diferentes.
- `boat_beached.png.import` e afins: use sempre o `uid` do 2D.
