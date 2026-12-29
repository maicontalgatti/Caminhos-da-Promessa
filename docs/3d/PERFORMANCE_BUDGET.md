# Orçamento de desempenho da versão 3D

Alvos do projeto e a situação de cada um. **Medido** = número obtido no computador de desenvolvimento;
**estimado** = conta, sem teste na máquina. Detalhes e método em [OPTIMIZATION_REPORT](OPTIMIZATION_REPORT.md).

## Máquinas-alvo
| | Mínima | Recomendada |
|---|---|---|
| Processador | Core i3 de 4ª geração | Core i5 de 8ª geração |
| Vídeo | Intel HD 4400 | Intel UHD 630 |
| Memória | 6 GB | 8 GB |
| Meta | 1280×720 a 30 FPS estáveis (33,3 ms) | 1920×1080 a 60 FPS (16,7 ms) |
| Nível indicado | Mínimo ou Baixo | Baixo |
| **Situação** | **Não testada.** Estimativa favorável | **Não testada.** GPU equivalente medida: 55 a 66 FPS de média no Baixo conforme a região, com pontos abaixo de 60 |

Nenhuma das duas máquinas foi usada até agora: não anuncie compatibilidade antes do teste real ([TASKS_3D](TASKS_3D.md)).

## Limites por quadro
| Item | Limite | Mínimo | Baixo | Médio | Alto | Ultra |
|---|---|---|---|---|---|---|
| Triângulos visíveis | 100 a 200 mil | 123 mil | 143 mil | 158 mil | 175 mil | 203 mil |
| Triângulos na sombra | — | 0 | 0 | 116 mil | 132 mil | 233 mil |
| Chamadas de desenho | < 150 | 73 | 76 | 131 | 145 | 202 |
| Luzes com sombra dinâmica | ≤ 1 | 0 | 0 | 1 | 1 | 1 |
| Mapa de sombra | 512 a 1024 (baixo) | sem | sem | 1024 | 2048 | 4096, 2 faixas |
| Textura por material | 512 a 1024 | 512 | 512 | 1024 | 1024 | 1024 |

Valores medidos (média de seis pontos da aldeia; 720p, Ultra em 1080p). Na estrada e em Dotã: 95 a 100 desenhos no Mínimo e no Baixo, 150 a 152 no Médio, 166 a 172 no Alto ([tabela](OPTIMIZATION_REPORT.md)). O Ultra passa de 150 desenhos e de 200 mil triângulos de propósito: é para placa dedicada.

## Memória
| Item | Limite | Medido |
|---|---|---|
| RAM do jogo | ≤ 1,5 GB | 527 a 658 MB (pico de 766 MB) |
| Memória de vídeo | — | 206 a 298 MB |
| Entrada numa região 3D | — | 2,1 a 3,8 s |
| Executável Windows | — | 220 MB só com a aldeia (o 2D tem 114,5 MB); com os 15 mapas ainda não exportado; `assets/3d/` tem 470 MB |

## Níveis
| Opção | Mínimo | Baixo | Médio | Alto | Ultra |
|---|---|---|---|---|---|
| Escala de renderização | 75% | 100% | 100% | 100% | 100% |
| Densidade do capim | 15% | 50% | 75% | 100% | 100% |
| Capim visível até | 11 m | 16 m | 22 m | 28 m | 36 m |
| Suavização de bordas | não | não | não | 2× | 4× |
| Brilho (glow) | não | não | não | leve | leve |

**Gráficos → Medir este computador e recomendar** testa os níveis na própria máquina e sugere um.

## Fora do projeto
Traçado de raios, iluminação global em tempo real, reflexos em espaço de tela, névoa volumétrica, texturas 4K por material e mais de uma luz com sombra.
