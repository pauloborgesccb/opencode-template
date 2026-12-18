# Benchmark de modelos locais para agente de código

Harness que mede, de forma automática e repetível, se um modelo local serve como agente de código no opencode. A tarefa: gerar um sistema fullstack (NestJS + SQLite na porta 4001, Next.js na 4000) a partir de [prompt.md](prompt.md), sem nenhuma intervenção humana.

## Como rodar

Requisitos: opencode, llama-server via [`../llama-menu.sh`](../llama-menu.sh) na porta 8080 (ajuste a variável BIN para o caminho do seu llama-server e MODELS_DIR para sua pasta de GGUFs), Node 20+ no PATH do script, portas 4000/4001 livres, `psmisc` (fuser).

```bash
./bench.sh <comando-llama-menu> <id-do-modelo-no-opencode>
# ex.: ./bench.sh qwen27 qwen3.8-27b-ud-iq3_s
```

O bench.sh: sobe o modelo (com /metrics), cria pasta limpa `run-<modelo>/` com permissões liberadas e guardrail local, roda o prompt via `opencode run` (headless, timeout 30min), valida com [validate.sh](validate.sh) e grava placar + tokens em `resultado-<modelo>.txt`.

## O placar (6 critérios automáticos)

1. Backend instala, seeda e sobe
2. Frontend builda
3. Valor inválido retorna 400
4. FK inexistente retorna 404
5. Endpoint de agregação com contrato e ordenação corretos
6. Typecheck do backend limpo

Mais 1 critério manual (reatividade da UI). O validate.sh mata processos nas portas 4000/4001 antes e depois (sem isso, o backend de uma rodada anterior gera PASS falso).

## Resultados obtidos (RTX 5080 16GB, set-dez/2026)

Servidor: [`../llama-menu.sh`](../llama-menu.sh) (llama-server), que aplica os parâmetros por modelo automaticamente. Comum a todos: flash-attn, offload total (`-ngl 999`), `--ubatch-size 1024`, `--jinja`. KV cache: K sempre q8_0; V q8_0 quando o GGUF < 8 GiB, senão q4_0. Contexto: 61440, reduzido a 32768 quando o GGUF >= 12 GiB.

| Alias | Modelo | Quantização | Ctx | KV (K/V) | Sampling (temp/top-p/top-k) | Extras | Placar | tok/s |
|---|---|---|---|---|---|---|---|---|
| `qwen27` | Qwen3.8-27B | UD-IQ3_S (3.4 bpw, 11.2 GiB) | 61440 | q8_0/q4_0 | 0.6 / 0.95 / 20 | MTP nativo, draft 2 | **6/6 (2x)** | **89.1** (56.5 sem MTP) |
| `qwen35` | Qwen3.6-35B-A3B (MoE 3B ativos) | UD-IQ3_S MTP (14.3 GiB) | 32768 | q8_0/q4_0 | 0.6 / 0.95 / 20 | MTP draft 2, `--n-cpu-moe 16` | 4/6 | 142.2 |
| `qwen4-35` | Qwen4-35B-A3B (MoE 3B ativos + engram 20B) | UD-IQ3_S (17.0 GiB + tabela 10.7 GiB na RAM) | 65536 | q8_0/q4_0 | 1.0 / 0.95 / 20 | MTP draft 2, `--n-cpu-moe 20`, llama.cpp b13435 | 5/6, 6/6, 0/6 | 40-46 |
| `qwen4-35q4` | Qwen4-35B-A3B | UD-Q4_K_XL (23.0 GiB + mesma tabela) | 65536 | q8_0/q4_0 | 1.0 / 0.95 / 20 | MTP draft 2, `--n-cpu-moe 26`, llama.cpp b13435 | 6/6, 0/6, 0/6 | 49-55 |
| `coder` | Qwen3-Coder-30B-A3B (MoE) | UD-Q3_K_XL (12.9 GiB) | 32768 | q8_0/q4_0 | 0.7 / 0.8 / 20, repeat 1.05 | `--n-cpu-moe 8` | 4/6 | 85.2 |
| `qwen4` | Qwen3.5-4B | Q4_K_M (2.6 GiB) | 61440 | q8_0/q8_0 | 0.7 / 0.8 / 20 | mmproj disponível | 3/6 | 175.6 |
| `qwen9` | Qwen3.5-9B | **Q8_0 MTP (9.1 GiB)** | 61440 | q8_0/q4_0 | 0.7 / 0.8 / 20 | MTP draft 2 | **4/6** | 135.1 |
| `qwen9-q4` | Qwen3.5-9B | Q4_K_M MTP (5.5 GiB) | 61440 | q8_0/q8_0 | 0.7 / 0.8 / 20 | MTP draft 2 | 2/6 | **146.5** (123.4 sem MTP) |
| `oss` | gpt-oss-20b (MoE) | MXFP4 nativo (11.3 GiB) | 61440 | q8_0/q4_0 | 1.0 / 1.0 / off | reasoning medium (high não melhorou) | 1/6 | 166.2 |
| `gemma12` | Gemma 4 12B IT | Q4_0 QAT (6.5 GiB) | 61440 | q8_0/q8_0 | 1.0 / 0.95 / 64 | mmproj (visão) | 0/6 | 88.2 |

Aprendizado de quantização que os dados sustentam: quant dinâmico (UD) em 3 bits de modelo grande > quant estático em 3-4 bits de modelo menor (o 27B UD-IQ3_S gabaritou; o Devstral 24B Q3_K_L estático, testado antes do harness, era inutilizável). QAT (gemma) preserva bem o Q4_0, mas não salva instruction-following fraco.

Placares por rodada em [resultados/](resultados/). 

## Capítulo Qwen4-35B-A3B (dez/2026)

Duas quants da unsloth, 3 rodadas de qualidade cada (lição 8) + medição de velocidade com [speed.sh](speed.sh) (3 cenários × 3 repetições, sem cache de prompt). Orquestração idempotente em [qwen4-tudo.sh](qwen4-tudo.sh); dados brutos em [resultados/rodada-qwen4-iq3](resultados/rodada-qwen4-iq3/) e [resultados/rodada-qwen4-q4](resultados/rodada-qwen4-q4/).

**Qualidade (placar automático, 6 critérios)**

| Quant | R1 | R2 | R3 | Média | Rodadas que terminaram: tempo / tokens gerados |
|---|---|---|---|---|---|
| UD-IQ3_S | 5/6 (frontend não buildou) | **6/6** | 0/6 | 3.7/6 | 1374s / 49k; 972s / 41k |
| UD-Q4_K_XL | **6/6** | 0/6 | 0/6 | 2.0/6 | **725s / 32k** |
| **UD-IQ3_S + `--reasoning-budget 8192`** (`qwen4-35-budget`), 6 rodadas | 5/6 (timeout 30 min, frontend), 6/6, 6/6 | 6/6, 6/6, 6/6 | | **35/36** | 702-1051s / 29-46k |
| **UD-Q4_K_XL + `--reasoning-budget 8192`** (`qwen4-35q4-budget`) | **6/6** | **6/6** | **6/6** | **18/18** | **586s**, 706s, 1235s / 29-44k |
| ref. `qwen27` | 6/6 | 6/6 | | 6/6 | 19-28 min / 30-50k |
| ref. `qwen35` | 4/6 | | | 4/6 (n=1; o 3/6 da rodada refino usou outro guardrail) | 888s |

Todos os 0/6 têm a mesma causa (`reason: length` no banco do opencode): no PRIMEIRO passo o modelo escreve o projeto inteiro dentro do raciocínio (~60k caracteres de código) e bate o teto de 16384 tokens de saída antes de chamar qualquer ferramenta. Não é loop degenerado nem crash. Quando não cai nisso, gabarita, e a Q4_K_XL fez o 6/6 mais rápido de todo o benchmark (12 min).

**Velocidade (médias de 3 repetições)**

| Quant | VRAM parada / pico 60k ctx | RAM do processo | Decode chat / código / contexto 11k | Prefill 11k | Aceitação MTP |
|---|---|---|---|---|---|
| UD-IQ3_S (`--n-cpu-moe 20`) | 13.5 / 14.1 GB | 7.8 GB | 40.0 / 46.0 / 43.3 tok/s | 1400 tok/s | 48-64% |
| UD-Q4_K_XL (`--n-cpu-moe 26`) | 14.2 / 14.8 GB | 13.2 GB | 49.0 / 54.7 / 53.0 tok/s | 942 tok/s | 50-63% |

A Q4_K_XL decodifica ~20% MAIS rápido mesmo com mais experts na RAM (hipótese, não medida isoladamente: IQ3_S é cara de dequantizar na CPU; K-quant é barata). O prefill segue o contrário, porque prefill é dominado pela GPU. Ambas ficam bem abaixo do `qwen35` (142 tok/s): o arquivo principal não cabe nos 16GB e o decode passa a depender da RAM.

**Configuração que funcionou (e as armadilhas que custaram rodadas inválidas)**

1. LM Studio 2.73 só tem a arquitetura experimental (`qwen4exp`) e falha com `unknown pre-tokenizer type: 'qwen4'`. Precisa de llama.cpp upstream com o PR #33626 (usado: release oficial b13435 CUDA 12.8, hash conferido).
2. Cada quant são 2 arquivos: o 2º é a tabela de n-gramas (engram, 11.5 GB) e vai para a RAM com `-ot per_layer_token_embd=CPU`. É byte a byte igual em todas as quants até Q4_K_XL (mesmo SHA256): baixe uma vez e use hardlink.
3. Contexto 32768 é insuficiente: o opencode manda ~22k de prompt e sobra pouco para o raciocínio, o que gerava `length` já no 1º passo. Com atenção híbrida o KV é barato: 64k custa só +226 MB.
4. VRAM "parada" mente: com `--n-cpu-moe 16` o modelo subia em 15.2 GB e dava CUDA OOM no 1º prompt de 22k. Calibre com prompt de 60k e exija pico ≤ ~14.8 GB.

**Teto de raciocínio resolveu.** Com `--reasoning-budget 8192` + `--reasoning-budget-message "Stop planning. Act now with tool calls, one step at a time."` (atalho `qwen4-35-budget`), a IQ3_S foi de 3.7/6 para **5.7/6**: nenhum 0/6, dois 6/6 em ~12 min (metade do tempo do `qwen27`) e um 5/6 por timeout no frontend. O raciocínio é cortado por resposta, não por tarefa: o modelo continua pensando a cada passo, só não escreve o projeto inteiro de uma vez.

A IQ3_S foi removida do disco após este veredito (atalhos `qwen4-35` e `qwen4-35-budget` saíram do llama-menu). `qwen4-35q4-budget` virou o default do opencode.

Veredito final (9 rodadas com budget): o Qwen4-35B-A3B com teto de raciocínio empata com o `qwen27` em confiabilidade (IQ3_S 35/36 em 6 rodadas; Q4_K_XL 18/18 em 3) e termina em 10-17 min, contra 19-28. A **Q4_K_XL é a escolhida**: mesmo placar, decode ~20% maior (49-55 vs 40-46 tok/s) e a rodada mais rápida de todo o benchmark (586s). O custo é 13 GB de RAM contra 8 GB, irrelevante com 62 GB. Ressalva: o 5/6 da IQ3_S foi timeout, não erro de código, e a diferença de qualidade entre as quants não aparece nesta tarefa.

## Lições (importam mais que o placar)

1. **Harness > modelo, até saturar.** As rodadas 1→4 foram de 0 pontos somados a 6/6 + 4/6 sem trocar nenhum peso, só melhorando AGENTS.md/guardrail: disciplina de workspace, armadilhas clássicas (ValidationPipe, 'use client', enableCors), checklist executável, timeout.
2. **Saturação de instrução é real e mensurável.** Ao passar de ~10-12 regras objetivas no guardrail, adicionar 3 regras novas REGREDIU os três modelos testados (4→3, 4→2, 3→2). Política: regra nova substitui antiga; regra de stack vai para skill (carrega sob demanda), não para o global.
3. **MTP é ganho grátis, mas exige tuning.** Com `--spec-draft-n-max 2`: +58% no 27B (aceitação 68%). Com 3: só +19% (aceitação 36%). Vale checar se o GGUF já embute as heads antes de baixar variante.
4. **Reasoning ganha de velocidade em tarefa autônoma.** O 27B "lento" foi o único a gabaritar, duas vezes. Modelos rápidos que não se auto-verificam (gpt-oss) estagnam mesmo com harness bom.
5. **Valide o validador.** Dois bugs de harness quase mudaram conclusões: porta ocupada gerando PASS falso e `((PASS++))` retornando erro com contador em zero.
6. **Em modelo pequeno, a quantização pode ser O gargalo.** O 9B foi de 2/6 (Q4_K_M) para 4/6 (Q8_0) custando só -8% de velocidade. Nos grandes, o UD de 3 bits segurou 6/6. Regra prática: sobrou VRAM? Suba o quant do modelo pequeno antes de trocar de modelo. (Ressalva: rodada única; variância não descartada.)
7. **Thinking compra consistência, não capacidade.** O MESMO Qwen3.8-27B em 3 rodadas com `--reasoning off`: 0/6 (4 min, desistiu cedo), 6/6 (14 min), 6/6 (**5 min**). Com thinking: 6/6 em 2/2, mas em 19-28 min. Ou seja: sem thinking ele é capaz e 2-4x mais rápido, mas falha ~1/3 das vezes; com thinking é confiável e lento. Regra: com verificação automática no circuito (loop /entregar, CI, benchmark), modelo direto + retry vence; sem rede de proteção, thinking. Em tarefa mecânica/browser, thinking só queima tokens (30k para abrir um browser).
8. **Rodada única mente.** A mesma config variou de 0/6 a 6/6 entre rodadas. Nenhuma conclusão deste benchmark vale com n=1; as deste README com uma rodada só (Q8 do 9B, regressão do refino) carregam essa ressalva. Mínimo honesto: 3 rodadas para afirmar algo.
9. **tok/s não é velocidade de tarefa; eficiência de tokens é a métrica que faltava.** Nemotron-3.5-Lightning: 92 tok/s (mais que o campeão) e 0/6 em 3/3 rodadas, todas por timeout, gastando 130k+ tokens de raciocínio onde o qwen27 usa 30-50k. Um modelo que "fala" 4x mais termina 4x menos. Compare sempre tokens-até-concluir, não só tok/s.
10. **Tamanho satura: o 550B da nuvem empatou com o 27B local.** Nemotron-3-Ultra-550B (hospedado, free) fez 6/6 em 25min (n=1), mesmo placar do Qwen3.8-27B local, mais lento que o 27B sem thinking (5-14min). Com harness e verificação, a tarefa satura antes do modelo: hardware de 16GB entrega qualidade de datacenter nesta classe de tarefa.
