# Trilha de estudo de ComfyUI

Seis workflows em ordem. Cada um acrescenta uma ideia nova ao anterior, então vale seguir a sequência.
Todos usam os modelos que o `models.yaml` baixa e a imagem `example.png` que já vem com o ComfyUI,
então rodam sem preparar nada.

## Como abrir

Arraste o arquivo `.json` do seu computador para a janela do ComfyUI. Os nodes vêm numerados na ordem
em que os dados passam. Clique em **Executar**.

Ao abrir, o campo **controle após gerar** do KSampler vem em `randomize`, que troca a semente a cada
execução. Mude para `fixed` quando quiser comparar o efeito de um único ajuste.

Para rodar sem navegador (bom para testar o servidor logo depois de instalar):

```bash
python scripts/run_workflow.py workflows/01_txt2img_sdxl.json
```

O resultado vai para `outputs/`. Se faltar um modelo, a mensagem diz qual node reclamou.

## A ideia central

O ComfyUI não trabalha com pixels direto. Ele gera a imagem num espaço comprimido chamado **latente**
e só no fim converte para pixels. Quase todo workflow é uma variação destas quatro etapas:

1. **Carregar** o modelo (o checkpoint entrega três peças: `MODEL`, `CLIP` e `VAE`).
2. **Condicionar**: o `CLIP` transforma seus prompts em instruções para o modelo.
3. **Amostrar**: o `KSampler` parte de ruído e limpa passo a passo até virar imagem (ainda em latente).
4. **Decodificar**: o `VAE` converte o latente em pixels.

Os prompts estão em inglês porque é o idioma em que esses modelos foram treinados.

## 01 · Texto para imagem (`01_txt2img_sdxl.json`)

O workflow mínimo. Tudo o que vem depois é este com peças a mais.

| Node | O que faz |
|---|---|
| 1. Checkpoint SDXL | Carrega o modelo. Saem `MODEL`, `CLIP` e `VAE`. |
| 2 e 3. Prompts | Positivo diz o que você quer; negativo, o que evitar. |
| 4. Latente vazio | Define o tamanho. SDXL foi treinado em torno de 1024×1024. |
| 5. KSampler | Gera a imagem. É onde ficam os ajustes que mais importam. |
| 6. VAE Decode | Latente para pixels. |
| 7. Salvar imagem | Grava em `ComfyUI/output/` (no Docker: `data/ComfyUI/output/`). |

Experimente no KSampler, um ajuste por vez e com a semente fixa:

- **seed**: outra semente, outra imagem para o mesmo prompt.
- **steps**: 10, 25, 40. Poucos passos deixam a imagem crua; muitos custam tempo com pouco ganho.
- **cfg**: 3, 7, 12. Baixo ignora o prompt; alto demais deixa a imagem saturada e dura.
- **sampler_name / scheduler**: troque `dpmpp_2m` + `karras` por `euler` + `simple` e compare.
- Tamanho: 1216×832 (paisagem) ou 832×1216 (retrato).

## 02 · LoRA (`02_lora.json`)

Um LoRA é um arquivo pequeno que ajusta o modelo para um estilo, personagem ou efeito. Ele entra
**entre** o checkpoint e o resto: recebe `MODEL` e `CLIP` e devolve os dois modificados. Repare que
os prompts agora usam o `CLIP` que sai do LoRA, não o do checkpoint.

O LoRA de exemplo (offset noise, oficial da Stability) aumenta o contraste: pretos mais fundos e luzes
mais fortes. A cena noturna do prompt foi escolhida para isso aparecer.

Experimente:

- `strength_model` em 0 (desligado), 0.8 e 1.5, com a semente fixa.
- Encadear dois LoRAs: a saída de um entra no outro.

Para usar um LoRA do Civitai:

```bash
python scripts/civitai.py search "detail" --type LORA --base "SDXL 1.0"
python scripts/civitai.py info <id>     # mostra as palavras-gatilho
python scripts/civitai.py get <id>      # baixa para models/loras
```

Depois escolha o arquivo no node **2. LoRA** e coloque as palavras-gatilho no prompt positivo. O LoRA
precisa ser da mesma família do checkpoint: LoRA de SDXL só funciona com checkpoint SDXL.

## 03 · Imagem para imagem (`03_img2img.json`)

Em vez de começar de um latente vazio, começa de uma imagem sua. O **VAE Encode** faz o caminho
inverso do Decode: pixels para latente.

O ajuste que manda aqui é o **denoise** do KSampler:

- `1.0`: ignora a imagem de entrada (vira texto para imagem).
- `0.65` (padrão do arquivo): mantém composição e cores, redesenha os detalhes.
- `0.3`: quase não muda, só retoca.

Experimente: 0.3, 0.5, 0.8 com a semente fixa. Depois troque a imagem no node **2. Imagem de entrada**
(o botão de upload envia do seu computador para o servidor).

## 04 · ControlNet (`04_controlnet_canny.json`)

No img2img, a imagem de entrada influencia tudo junto: forma e cor. O ControlNet separa as coisas:
ele extrai **só a estrutura** (aqui, os contornos) e obriga a imagem nova a segui-la, com cores e
estilo livres. Por isso o prompt pede uma foto realista e o desenho vira foto com a mesma pose.

| Node | O que faz |
|---|---|
| 4. Canny (contornos) | Extrai as bordas da imagem de referência. |
| 5. Ver contornos | Mostra exatamente o que o ControlNet recebe. Olhe aqui primeiro quando o resultado sair estranho. |
| 6 e 7. ControlNet | Carrega o modelo "union", que atende vários tipos de controle, e avisa que este é de contornos. |
| 10. Aplicar ControlNet | Mistura o controle nos dois prompts. |

Experimente:

- `strength` em 0.4, 0.7, 1.0: quanto os contornos mandam.
- `end_percent` em 0.5: o controle solta na metade e o modelo termina livre.
- Limiares do Canny: valores menores pegam mais linhas.
- Outro tipo: instale um preprocessador de profundidade ou pose pelo `comfyui_controlnet_aux` (já vem
  instalado), ligue no lugar do Canny e troque o tipo no node 7 para `depth` ou `openpose`.

## 05 · IPAdapter (`05_ipadapter.json`)

O contrário do ControlNet: a referência passa **estilo e aparência**, não a estrutura. Funciona como um
prompt em forma de imagem. Ele altera o `MODEL`, então fica entre o checkpoint e o KSampler, como um LoRA.

O prompt pede um gato num jardim e a referência é o desenho infantil: o resultado esperado é um gato
com aquelas cores e aquele traço.

Experimente:

- `weight` em 0.4, 0.8, 1.2.
- `weight_type` em `style transfer`: pega só o estilo, sem copiar o conteúdo.
- Junte com o 04: IPAdapter no `MODEL` e ControlNet nos prompts, no mesmo workflow.

## 06 · Imagem para vídeo com Wan 2.1 (`06_wan_i2v.json`)

Mesma lógica, com as peças separadas: em vez de um checkpoint único, o modelo de vídeo, o encoder de
texto e o VAE vêm de arquivos diferentes. O KSampler gera todos os quadros de uma vez.

- **5. Primeiro quadro**: a imagem que será animada. Use uma saída do workflow 01 para um resultado melhor.
- **7. Prompt positivo**: descreva o movimento, não a cena (a cena já está na imagem).
- **9. Tamanho e duração**: `length` é o número de quadros. A 16 fps, 33 quadros dão 2 segundos e 81 dão 5.

Pede uma placa de 24 GB de VRAM e leva alguns minutos. Comece com os valores do arquivo (512×512,
33 quadros) e só depois aumente. O vídeo sai em `ComfyUI/output/video/`.

## Depois da trilha

A galeria **Modelos** do próprio ComfyUI (barra lateral) traz dezenas de workflows oficiais prontos. Com o que
esta trilha cobre você consegue ler a maioria deles: são as mesmas quatro etapas com peças diferentes.
