#!/usr/bin/env bash
# speed.sh <comando-llama-menu> [repeticoes]
# Mede velocidade bruta do modelo, separada da qualidade (bench.sh):
# prefill (tok/s de prompt), decode (tok/s de geração), aceitação do MTP, VRAM e RAM.
# Três cenários fixos, N repetições cada (default 3). Saída: speed-<modelo>.tsv + resumo.

MODELO="${1:?uso: speed.sh <comando-llama-menu> [repeticoes]}"
REP="${2:-3}"
BENCH_DIR="$HOME/bench"
OUT="$BENCH_DIR/speed-$MODELO.tsv"
URL=http://127.0.0.1:8080

echo "=== [$MODELO] subindo servidor ==="
nohup ~/llama-menu.sh "$MODELO" > "$BENCH_DIR/server-speed-$MODELO.log" 2>&1 &
for i in $(seq 1 150); do sleep 2; curl -sf $URL/health >/dev/null && break; done
curl -sf $URL/health >/dev/null || { echo "servidor não subiu"; tail -20 "$BENCH_DIR/server-speed-$MODELO.log"; exit 1; }

VRAM=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits)
RSS=$(ps -o rss= -C llama-server | awk '{s+=$1} END {printf "%.1f", s/1048576}')

# contexto longo (~8k tokens): o próprio llama-menu.sh repetido como "código para revisar"
LONGO=$(head -c 28000 < <(while :; do cat ~/llama-menu.sh; done))

req() {  # $1 = conteúdo, $2 = max_tokens -> imprime timings em TSV
  jq -n --arg c "$1" --argjson m "$2" \
    '{messages:[{role:"user",content:$c}], max_tokens:$m, cache_prompt:false}' |
  curl -s $URL/v1/chat/completions -H 'Content-Type: application/json' -d @- |
  jq -r '.timings | [.prompt_n, (.prompt_per_second|floor), .predicted_n,
          (.predicted_per_second*10|floor/10), (.draft_n // 0), (.draft_n_accepted // 0)] | @tsv'
}

printf "cenario\trep\tprompt_n\tprefill_tok_s\tgen_n\tdecode_tok_s\tdraft_n\tdraft_aceitos\n" > "$OUT"
for r in $(seq 1 "$REP"); do
  printf "chat\t$r\t%s\n"   "$(req 'Explique em 5 parágrafos a diferença entre processo e thread no Linux.' 1024)" >> "$OUT"
  printf "codigo\t$r\t%s\n" "$(req 'Escreva um service NestJS completo com TypeORM para CRUD de despesas, com DTOs validados e testes unitários.' 2048)" >> "$OUT"
  printf "longo\t$r\t%s\n"  "$(req "Revise o script abaixo e liste 5 problemas.\n\n$LONGO" 512)" >> "$OUT"
done

pkill -x llama-server 2>/dev/null

{
  echo "modelo: $MODELO | VRAM usada: ${VRAM} MiB | RAM do llama-server: ${RSS} GiB"
  column -t -s $'\t' "$OUT"
  echo "--- médias por cenário ---"
  awk -F'\t' 'NR>1 {n[$1]++; p[$1]+=$4; d[$1]+=$6; dn[$1]+=$7; da[$1]+=$8}
    END {for (c in n) printf "%-7s prefill %7.0f tok/s | decode %6.1f tok/s | aceitação MTP %s\n",
      c, p[c]/n[c], d[c]/n[c], (dn[c] ? sprintf("%.0f%%", 100*da[c]/dn[c]) : "n/a")}' "$OUT"
} | tee "$BENCH_DIR/speed-$MODELO.txt"
