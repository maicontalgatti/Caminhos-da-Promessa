# Arquitetura da versão 3D

## Ideia central
O mapa 2D (`GameMap`) roda com o desenho desligado e continua dono de tudo o que é regra. `View3D` lê as posições e os
estados dele a cada quadro e mostra em 3D, com **16 px = 1 m** (x → x, y → z). Entrada do jogador vira direção relativa
à câmera e volta para o `Player` do 2D.

```
Player / NPCs / missões / relógio / clima (2D, autoritativo)
        │ posições, estados, fase do dia
        ▼
View3D ── RegionScene3D (terreno, cenário, plantas, capim)
   ├──── Actor3D (personagens e animais animados)
   ├──── SkyLight3D (sol, céu, névoa) · Effects3D (fogo, fumaça, chuva, pássaros, pegadas)
   ├──── CameraRig3D (terceira e primeira pessoa)
   └──── Overlay3D (etiqueta de interação, setas de objetivo, falas soltas)
```

| Arquivo | Papel |
|---|---|
| `scripts/view3d/view3d.gd` | Liga, desliga e suspende o 3D; espelha objetos e personagens |
| `scripts/view3d/region_scene3d.gd` | Monta a região, escolhe LOD, distribui capim e árvores distantes |
| `scripts/view3d/graphics3d.gd` | Níveis, opções e aplicação ao motor |
| `scripts/view3d/graphics_settings.gd` | Tela de opções e medição automática |
| `scripts/view3d/materials3d.gd` | Materiais compartilhados e escolha da variante de shader |
| `scripts/view3d/sky_light.gd` | Luz por fase do dia e clima |
| `scripts/view3d/perf_overlay.gd` | Painel de desempenho (F4, só em desenvolvimento) |
| `scripts/view3d/portraits3d.gd` | Retratos dos diálogos |
| `scripts/view3d/trough3d.gd` | Bebedouro do curral: nível da água por cântaro e o gesto de despejar |
| `scripts/view3d/spring3d.gd` | Água da nascente da serra (poça e fio que cai) |
| `scripts/view3d/mouse_speed_row.gd` | Controle deslizante da sensibilidade do mouse (Controles e Gráficos) |

Região sem pasta em `assets/3d/` fica em 2D, com um aviso na tela na primeira visita. Cena dirigida suspende o 3D e o devolve no fim.

## Interface no 3D
- O 2D usa tela de referência de 480×270. No 3D ela é maior (`UI_BASE` em `graphics3d.gd`: 768×432, 640×360 ou 480×270), então painéis e textos ocupam menos espaço. `View3D._take_over()` guarda e devolve os valores do 2D.
- A caixa de conversa no 3D tem no máximo 380 px de largura e a altura do conteúdo (`dialogue_box.gd`, `_fit()`); no 2D nada mudou.
- O mouse é lido em pixels da tela (`screen_relative`), não da interface: a sensação é a mesma em qualquer tamanho de janela.

## Luz e cor
Medido no Godot 4.7.2, renderer Compatibility, com cartões cinza (não é o que a documentação do motor sugere):

- texturas `source_color` **não** são convertidas para linear e a conta de luz sai em espaço de tela: 0,5 × 0,5 aparece como 0,25;
- tons quase pretos são esmagados na saída (0,05 → 0,027);
- a passada extra do **sol com sombra**, só ela, tem a saída convertida de linear para sRGB (0,25 → 0,537).

Era essa a causa da imagem lavada e amarelada. Os shaders do projeto (`scripts/view3d/shaders/common.gdshaderinc`) fazem a conta inteira:

1. `dec()` leva cada textura de cor para linear;
2. luz do céu e do chão (hemisfério) × oclusão assada com reflexo colorido, mais sol e até duas fogueiras;
3. `aerial()` soma a névoa por distância e altura;
4. `tone()` aplica a curva fílmica e a saída sRGB, já compensando o esmagamento dos pretos.

Como a curva está no shader, nenhum nível até o Médio precisa de quadro intermediário, que é caro em GPU integrada.

### Dois caminhos de shader
| | Uma passada (`*_fast.gdshader`) | Completo |
|---|---|---|
| Níveis | Mínimo e Baixo | Médio, Alto, Ultra |
| Sol | assado por vértice (cenário) e no mapa `sun_mask.png` (chão e quem anda) | luz do motor com sombra dinâmica |
| Mapa de normais | não | sim |

O corpo é o mesmo arquivo (`*_body.gdshaderinc`), com `#define FAST`. Os dois foram comparados em quatro vistas: diferença
média de 3 a 5 níveis em 255. No Médio e no Alto a vegetação usa uma passada onde a diferença não se vê (capim nos dois;
copas no Médio).

No caminho completo a passada do sol soma `sun_pass() = linear(final com sol − final sem sol)`: o inverso exato da conversão
que o motor aplica, para o resultado ser igual ao da passada única.

## Conteúdo assado
`tools/art3d/bl_region.py` grava por vértice a luz indireta e o sol das quatro fases (manhã, dia, tarde, noite); o jogo mistura
as fases conforme o relógio. As direções do sol existem em dois lugares, `scripts/view3d/sky_light.gd` e `tools/art3d/bl_common.py`;
um teste garante que são iguais.

O chão combina quatro mapas de 1600×1200 (20 px por metro): `control.png` (terra, calçamento, secura, oclusão),
`ground.png` (cor de cada ponto e cascalho), `relief.png` (sulcos de carroça, pegadas, erosão) e `sun_mask.png`. As serras são
geradas com erosão por `tools/art3d/make_hills.py`.

## Vegetação
- Oito espécies feitas de plantas fotografadas. Perto: malha com cartas de folhagem (dois níveis de detalhe). Longe: fotos da própria planta.
- **Sem pontilhado:** a carta que ficaria na frente da câmera encolhe até sumir; a que aparece de lado também.
- **Árvore entre a câmera e o viajante:** abre inteira, copa e galhos, e fica só o tronco baixo (`tree_open()` em `common.gdshaderinc`; `Materials3D.wood()`). Não vale em primeira pessoa nem para a sombra.
- Capim em `MultiMesh` por célula de terreno, distribuído por umidade, secura e distância dos caminhos.
- Vento, e o capim que se deita sob os pés, são contas por vértice.

## Refazer a arte
Só é preciso se a disposição de um mapa 3D mudar no 2D ou para melhorar a arte. O exemplo é da aldeia; troque o nome da região para refazer outra. Blender portátil em `tools/blender/` (fora do Git).

```powershell
$g = ".\tools\godot\Godot_v4.7.2-stable_win64_console.exe"; $b = ".\tools\blender\blender.exe"
python tools/art3d/fetch_assets.py                                                      # baixa as fontes CC0 (só na primeira vez)
python tools/art3d/make_textures.py
& $g --headless --path . --script res://tools/art3d/export_layout.gd -- canaan_village  # lê o mapa 2D
python tools/art3d/make_hills.py canaan_village
& $b -b --factory-startup --python tools/art3d/bl_region.py -- canaan_village           # cerca de 3 min
& $b -b --factory-startup --python tools/art3d/bl_loose.py                              # objetos soltos (jarro, marco, cocho...)
& $g --headless --path . --import
python tools/art3d/make_manifest.py
```
Espere o Blender terminar antes de importar: importar no meio mistura chão antigo com relevo novo.

## Uma região nova
1. Exportar a disposição: `export_layout.gd -- <região>`.
2. Descrever em `tools/art3d/regions.py` o que o mapa 2D não diz: o traçado da estrada (pontos; os cantos são arredondados), as saídas, onde o chão sobe (`swell`), os patamares (`shelves`), as clareiras planas e o jeito dos morros. Com `ground_layers = True`, as camadas `Rock`, `Camp` e `Green` do 2D viram lajedo, chão pisado e verde úmido.
3. Rodar `make_hills.py <região>`, `bl_region.py -- <região>`, `--import`, `copy_import.py <pasta>` (compressão e mipmaps iguais aos da aldeia) e `--import` de novo. Prop sem peça 3D precisa de uma função em `tools/art3d/bl_props.py`.
4. Registrar a pasta em `REGIONS` (`scripts/view3d/view3d.gd`) e, se houver gente nova, o corpo em `bl_people.py` e as cores em `actor3d.gd`.
5. Acrescentar pontos de medição em `tools/view3d/bench.gd`. Os testes `view3d` e o autoteste do executável cobrem toda região registrada.

Depois de mexer nos geradores, refaça a aldeia numa pasta à parte (variável `ART3D_OUT`) e compare com a atual: ela não pode mudar por causa de outra região.
