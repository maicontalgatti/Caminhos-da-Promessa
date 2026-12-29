# Relatório de otimização da versão 3D

Números de 2026-12-28. Tudo na seção "Medido" veio de execução real; estimativas estão numa seção própria.

## Como foi medido
- Computador de desenvolvimento: Core i7-10510U, 32 GB de RAM, Windows 11. GPUs: **Intel UHD Graphics** integrada (24 EU,
  mesma família da UHD 630) e **NVIDIA MX230**.
- Partida de verdade na aldeia (moradores, interface, efeitos), clima limpo, de manhã, sem sincronia vertical nem limite de quadros.
  Seis pontos fixos, cinco em terceira pessoa e um em primeira; o bosque é o pior caso.
- Ferramenta: `tools/view3d/bench.tscn`. "Antes" é a versão 3D anterior à reforma visual, no mesmo roteiro.
- **Precisão:** entre rodadas idênticas há até uns 10% de variação (notebook, relógio da GPU variável, outros programas abertos).
  Diferença menor que isso é empate.

## Medido: antes e depois da reforma visual

### Intel UHD, 1280×720
| Nível | FPS antes | FPS depois | ms antes | ms depois | Pior 1% (ms) | Bosque (ms) | Desenhos | Resultado |
|---|---|---|---|---|---|---|---|---|
| Mínimo | 128,8 | 136,1 | 7,77 | 7,35 | 13,4 → 12,6 | 10,4 → 8,1 | 66 → 73 | empate |
| Baixo | 110,8 | 130,8 | 9,02 | 7,65 | 15,2 → 14,1 | 13,1 → 10,0 | 73 → 76 | 15% mais rápido |
| Médio | 90,2 | 97,4 | 11,09 | 10,27 | 23,0 → 18,7 | 18,9 → 12,3 | 106 → 131 | empate; bosque 35% mais rápido |
| Alto | 51,0 | 50,4 | 19,61 | 19,83 | 33,4 → 29,6 | 29,3 → 26,4 | 147 → 145 | empate |

### Intel UHD, 1920×1080
| Nível | FPS antes | FPS depois | ms antes | ms depois | Pior 1% (ms) | Bosque (ms) | Resultado |
|---|---|---|---|---|---|---|---|
| Baixo | 53,5 | 65,9 | 18,69 | 15,16 | 35,6 → 28,7 | 31,6 → 23,2 | 19% mais rápido |
| Médio | 49,4 | 50,1 | 20,22 | 19,96 | 41,4 → 32,0 | 38,3 → 26,2 | empate; bosque 32% mais rápido |
| Alto | — | 24,8 | — | 40,29 | 62,7 | 57,6 | não indicado para integrada |

O Baixo em 1080p passou de 60 FPS **na média**. Não é 60 constante: no curral a média foi 15,9 ms, e no bosque 23,2 ms (43 FPS).
As rodadas feitas ao longo da otimização, no mesmo dia, variaram de 53,5 a 65,9 FPS.

### Regiões novas (Intel UHD, 2026-12-28)
Mesmo método, seis pontos por região. A aldeia foi medida de novo na mesma sessão, para comparar.

| Região | Tamanho | Nível | FPS | ms | Pior 1% (ms) | Bosque (ms) | Desenhos | Triângulos (+ sombra) |
|---|---|---|---|---|---|---|---|---|
| Caminho das Caravanas | 720p | Mínimo | 149,2 | 6,70 | 10,3 | 7,5 | 95 | 79 mil |
| | 720p | Baixo | 157,2 | 6,36 | 10,2 | 7,5 | 99 | 99 mil |
| | 720p | Médio | 104,7 | 9,55 | 15,0 | 10,7 | 150 | 125 mil (+69 mil) |
| | 720p | Alto | 46,7 | 21,43 | 42,6 | 25,9 | 172 | 156 mil (+77 mil) |
| | 1080p | Baixo | 59,4 | 16,83 | 30,4 | 21,2 | 99 | 104 mil |
| | 1080p | Médio | 46,2 | 21,63 | 34,6 | 26,8 | 150 | 126 mil (+69 mil) |
| Dotã | 720p | Mínimo | 89,2 | 11,21 | 18,2 | 10,5 | 95 | 102 mil |
| | 720p | Baixo | 100,3 | 9,97 | 21,5 | 8,7 | 100 | 110 mil |
| | 720p | Médio | 114,7 | 8,71 | 12,5 | 9,4 | 152 | 137 mil (+74 mil) |
| | 720p | Alto | 52,7 | 18,97 | 27,5 | 21,7 | 166 | 163 mil (+77 mil) |
| | 1080p | Baixo | 54,8 | 18,25 | 44,5 | 21,1 | 100 | 125 mil |
| | 1080p | Médio | 45,7 | 21,89 | 34,4 | 25,0 | 152 | 145 mil (+74 mil) |
| Aldeia (repetida) | 720p | Baixo | 136,2 | 7,34 | 17,8 | 8,0 | 76 | 141 mil |
| | 720p | Médio | 98,6 | 10,14 | 15,9 | 10,5 | 128 | 158 mil (+117 mil) |

- **Uma rodada só por região.** Em Dotã o Mínimo e o Baixo saíram mais lentos que o Médio, com o tempo de processador quase dobrado e o de GPU normal:
  sinal de outra coisa ocupando o computador naquele momento. Repetir antes de tirar conclusão desses dois números.
- Baixo em 1080p fica um pouco abaixo de 60 FPS de média nas duas regiões.
- O Médio encosta no limite de 150 desenhos: a próxima região precisa juntar mais objetos soltos.
- RAM de 527 a 658 MB (pico de 766 MB); memória de vídeo de 240 a 256 MB; entrada de 2,4 a 3,8 s.

### Trilha da serra (outro computador, Linux, 2026-12-28)
Intel UHD de 13ª geração (Raptor Lake-P), Debian 13, Mesa 25.0.7. **Não compare com as tabelas acima:** a máquina é mais nova e mais rápida.
Dotã foi medida na mesma sessão, como referência. Uma rodada, 1 s por ponto; em "1080p" a janela ficou com 1920×1011.

| Região | Tamanho | Nível | FPS | ms | Pior 1% (ms) | Desenhos | Triângulos (+ sombra) |
|---|---|---|---|---|---|---|---|
| Serra | 720p | Baixo | 175,7 | 5,69 | 12,5 | 105 | 124 mil |
| | 720p | Médio | 185,4 | 5,39 | 11,5 | 149 | 146 mil (+87 mil) |
| | 1080p | Baixo | 133,6 | 7,49 | 15,7 | 105 | 129 mil |
| | 1080p | Médio | 117,2 | 8,53 | 16,7 | 151 | 148 mil (+89 mil) |
| Dotã | 720p | Baixo | 178,9 | 5,59 | 11,4 | 100 | 113 mil |
| | 720p | Médio | 176,4 | 5,67 | 11,8 | 152 | 137 mil (+75 mil) |
| | 1080p | Baixo | 129,4 | 7,73 | 15,0 | 103 | 116 mil |
| | 1080p | Médio | 119,9 | 8,34 | 16,7 | 154 | 145 mil (+75 mil) |

A serra custa o mesmo que Dotã, dentro do ruído.

### Belém, Galileia, mar, deserto, Egito e interiores (mesmo computador da serra, 2026-12-28)
Uma rodada, 1280×720, quatro ou cinco pontos por região (dois no interior), 1 s por ponto. Com outros programas abertos: diferença entre níveis da mesma região é ruído.

| Região | Nível | FPS | ms | Pior 1% (ms) | Desenhos | Triângulos (+ sombra) |
|---|---|---|---|---|---|---|
| Colinas de Belém | Baixo | 261,0 | 3,83 | 10,89 | 103 | 133 mil |
|  | Médio | 169,8 | 5,89 | 13,36 | 145 | 152 mil (+78 mil) |
| Campos de Boaz | Baixo | 161,0 | 6,21 | 13,5 | 80 | 138 mil |
|  | Médio | 178,7 | 5,59 | 11,36 | 125 | 154 mil (+88 mil) |
| Campos de Belém (pastores) | Baixo | 148,1 | 6,75 | 18,15 | 58 | 99 mil |
|  | Médio | 192,7 | 5,19 | 14,39 | 109 | 113 mil (+77 mil) |
| Margem da Galileia | Baixo | 229,4 | 4,36 | 14,94 | 56 | 72 mil |
|  | Médio | 142,3 | 7,03 | 24,82 | 83 | 82 mil (+56 mil) |
| Acampamento junto ao mar | Baixo | 256,7 | 3,89 | 7,73 | 83 | 227 mil |
|  | Médio | 206,3 | 4,85 | 11,47 | 121 | 236 mil (+188 mil) |
| Deserto de Sim | Baixo | 154,0 | 6,49 | 19,23 | 94 | 230 mil |
|  | Médio | 211,7 | 4,72 | 13,11 | 123 | 240 mil (+110 mil) |
| Casa egípcia | Baixo | 169,1 | 5,91 | 12,75 | 75 | 105 mil |
|  | Médio | 143,5 | 6,97 | 15,5 | 95 | 112 mil (+72 mil) |
| Celeiros do Egito | Baixo | 178,1 | 5,61 | 12,32 | 59 | 72 mil |
|  | Médio | 173,9 | 5,75 | 13,95 | 90 | 71 mil (+64 mil) |
| Casa de Ezer (interior) | Baixo | 278,6 | 3,59 | 9,3 | 6 | 29 mil |
|  | Médio | 242,3 | 4,13 | 9,74 | 6 | 29 mil |
| Aldeia (referência) | Baixo | 186,1 | 5,37 | 11,96 | 76 | 142 mil |
|  | Médio | 180,2 | 5,55 | 12,15 | 128 | 156 mil (+117 mil) |

- Todas abaixo de 150 desenhos. As mais pesadas em triângulos são o acampamento do mar (até 30 pessoas e animais) e o deserto; com 18 ou mais em cena, só quem está a menos de 15 m faz sombra dinâmica.
- Não medido: 1080p, Mínimo, Alto e Ultra nestas regiões, e qualquer uma delas nas máquinas-alvo.

### Efeitos do ROADMAP (outro computador, 2026-12-29)
Notebook Linux (Debian 13) com Intel Graphics RPL-P, bem mais rápida que a UHD das outras tabelas: **só vale comparar antes com depois**.
Aldeia, 1280×720, tempo limpo, duas rodadas de cada.

| Etapa | Nível | FPS antes | FPS depois | GPU antes (ms) | GPU depois (ms) | Pior 1% depois (ms) |
|---|---|---|---|---|---|---|
| 1. Nuvens | Baixo | 457 e 464 | 437 e 436 | 1,49 | 1,65 | 4,0 |
| | Médio | 326 e 328 | 318 e 317 | 2,39 | 2,47 | 5,3 |
| 2. Cenas dirigidas | Baixo | 437 e 436 | 433 e 441 | 1,65 | 1,65 | não anotado |
| | Médio | 318 e 317 | 314 e 317 | 2,47 | 2,47 | não anotado |
| 3. Partículas e vapor, dia | Baixo | 434 | 423 | 1,67 | 1,66 | 4,6 |
| | Médio | 315 | 318 | 2,50 | 2,51 | 5,1 |
| 3. Com chuva | Baixo | 426 e 433 | 431 e 423 | 1,66 | 1,68 | 4,9 |
| | Médio | 314 e 317 | 310 e 313 | 2,51 | 2,53 | 5,4 |
| 3. Manhã com bruma | Baixo | 430 | 413 | 1,67 | 1,74 | 4,4 |
| | Médio | 315 | 304 | 2,54 | 2,66 | 5,1 |
| 4. Feixes de luz, manhã | Baixo (sem feixes) | 424 e 412 | 412 (e 406 a 419 em quatro repetições) | 1,74 | 1,74 | 4,5 |
| | Médio | 301 e 303 | 293 e 298 | 2,66 | 2,72 | 5,8 |
| 4. De dia (sem feixes) | Baixo | 423 | 424 | 1,67 | 1,67 | 4,3 |
| | Médio | 318 | 316 | 2,50 | 2,50 | 5,3 |
| 5. Água, margem da Galileia | Baixo | 487 e 488 | 458 e 489 | 1,38 | 1,42 | 4,7 |
| | Médio | 380 e 372 | 376 e 382 | 1,95 | 1,99 | 4,8 |
| 5. Água, aldeia (só bebedouro) | Baixo | 426 | 422 | 1,66 | 1,67 | 4,8 |
| | Médio | 317 | 319 | 2,50 | 2,52 | 4,8 |
| 6. Cenas com efeito, aldeia (sem cena) | Baixo | 426 | 421 | 1,67 | 1,66 | 4,4 |
| | Médio | 309 | 314 | 2,50 | 2,50 | 5,1 |
| 7. Casario, casa no Egito | Baixo | 448 | 452 | 1,35 | 1,40 | 5,2 |
| | Médio | 383 | 382 | 1,94 | 1,98 | 4,5 |
| 7. Casario, campos de Belém | Baixo | 397 | 400 | 1,82 | 1,83 | 4,9 |
| | Médio | 318 | 307 | 2,52 | 2,55 | 5,7 |

Com a lente da etapa 7 a travessia do mar ficou em 367 FPS no Baixo e 281 no Médio (eram 372 e 280).

Cenas inteiras da etapa 6 (720p, `bench.gd` com `cena=<id>`, relógio 6x; a versão anterior não desenhava os efeitos, então não há "antes"):

| Cena | Nível | FPS | GPU (ms) | Pior 1% (ms) |
|---|---|---|---|---|
| Travessia do mar | Baixo | 372 | 1,91 | 5,5 |
| | Médio | 280 | 2,79 | 6,4 |
| Tempestade (margem) | Baixo | 398 | 1,80 | 4,5 |
| | Médio | 305 | 2,55 | 5,4 |
| Anúncio aos pastores | Baixo | 355 | leitura inválida do contador | 6,6 |
| | Médio | 306 | 2,52 | 5,7 |

Na etapa 4 uma rodada do Baixo deu 200 FPS, com travadas de 46 ms. Repetida quatro vezes não voltou: tratada como interferência da máquina.

Na etapa 3 o "antes" é o commit da etapa 2, medido na mesma sessão. Dia e manhã tiveram uma rodada só.
Desenhos no Médio (pico, não média): 148 → 150 de dia, 147 → 151 com chuva, 158 → 161 de manhã. A meta é menos de 150; de manhã o pico já passava antes.
O `bench` agora aceita tempo e hora no fim da linha: `... canaan_village rain 0.35`.

A etapa 2 não custa nada fora das cenas. Dentro delas não houve medição sem limite de quadros: nas 89 fotos das seis cenas (Baixo e Médio) o jogo
ficou no limite de 60 FPS, com até 231 mil triângulos (caravana em Dotã, no Médio).

### NVIDIA MX230, 1920×1080 (só depois)
| Nível | FPS | ms | Pior 1% (ms) | Desenhos |
|---|---|---|---|---|
| Médio | 106,9 | 9,35 | 12,6 | 128 |
| Alto | 56,1 | 17,82 | 22,5 | 145 |
| Ultra | 37,6 | 26,59 | 36,1 | 202 |

### Memória
| | Antes | Depois |
|---|---|---|
| RAM (pico), Intel | 573 MB (602 MB) | 533 a 603 MB (667 a 680 MB) |
| Memória de vídeo no Baixo, 720p | 193 MB | 206 MB |
| Memória de vídeo no Alto, 720p | 230 MB | 261 MB |

## O que deu resultado
Medido com variantes intercaladas na mesma execução (tempo de GPU, Intel UHD), para a variação entre rodadas não enganar.

| Mudança | Ganho | Onde vale |
|---|---|---|
| Tirar o ajuste de contraste em passada extra | 1,2 a 2,3 ms | Alto e Ultra (720p) |
| Uma faixa de sombra em vez de duas | 1,4 a 1,6 ms e 12 a 24 desenhos | Alto (720p) |
| Copas sem corte de carta lateral e sem filtro anisotrópico | 0,6 a 1,7 ms | Mínimo e Baixo (bosque, 1080p) |
| Copas numa passada só | 0,3 (praça) a 1,9 ms (bosque) | Aplicada ao Médio; medida no Alto (720p) |
| Capim numa passada só | 0,2 a 0,7 ms | Médio e Alto (720p) |
| Capim sem filtro anisotrópico | 0,6 ms | Mínimo e Baixo (1080p) |

Sem isolamento próprio, mas parte do resultado: curva fílmica no shader (sem quadro intermediário), sol assado por vértice, árvores da
frente desenhadas primeiro, árvores fora do quadro cortadas uma a uma e serras numa textura única.

## O que foi tentado e não valeu
- **Escala de renderização reduzida até 1080p:** na integrada o quadro intermediário custa mais do que economiza. Só o Mínimo a usa.
- **Tirar o desgaste das paredes e a textura das serras:** diferença dentro do ruído; ficaram.

## Estimado (não medido)
- **Intel HD 4400 (mínima):** 20 EU de geração mais antiga e memória DDR3. Supondo de 2 a 3 vezes o tempo de GPU da UHD e o dobro do de CPU,
  o Baixo em 720p ficaria entre 15 e 28 ms (conforme CPU e GPU trabalhem ao mesmo tempo ou em fila), dentro dos 33,3 ms. É conta, não medição: o driver OpenGL dela não foi testado.
- **Intel UHD 630 (recomendada):** mesma família e mesmo número de EU da GPU medida, com mais folga de energia em desktop. Espera-se desempenho
  igual ou um pouco melhor que a tabela da UHD.

## Repetir a medição
```powershell
$g = ".\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
& $g --path . res://tools/view3d/bench.tscn -- C:/TEMP/saida.json low,medium 1280x720
& $g --path . res://tools/view3d/isolate.tscn -- low 1920x1080   # custo de cada parte da cena
```
Use uma pasta de usuário descartável em `APPDATA`, feche programas pesados e rode mais de uma vez.
