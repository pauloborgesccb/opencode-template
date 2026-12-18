#!/usr/bin/env bash
# rodadas.sh <comando-llama-menu> <id-opencode> [n] [pasta-destino]
# Lição 8: rodada única mente. Roda speed.sh uma vez e bench.sh N vezes (default 3),
# arquivando cada rodada para nada se perder entre execuções.

MODELO="${1:?uso: rodadas.sh <comando-llama-menu> <id-opencode> [n] [destino]}"
OC_ID="${2:?informe o id do modelo no opencode}"
N="${3:-3}"
BENCH_DIR="$HOME/bench"
DEST="${4:-$BENCH_DIR/rodada-$MODELO}"
mkdir -p "$DEST"

bash "$BENCH_DIR/speed.sh" "$MODELO" 3 && cp "$BENCH_DIR/speed-$MODELO".{txt,tsv} "$DEST/"

for r in $(seq 1 "$N"); do
  echo "##### [$MODELO] rodada $r/$N #####"
  bash "$BENCH_DIR/bench.sh" "$MODELO" "$OC_ID"
  cp "$BENCH_DIR/resultado-$MODELO.txt" "$DEST/resultado-r$r.txt"
  cp "$BENCH_DIR/opencode-$MODELO.log"  "$DEST/opencode-r$r.log"
done

echo "##### [$MODELO] placares #####"
grep -H "PLACAR\|tempo_total_s\|tokens_predicted_total " "$DEST"/resultado-r*.txt
