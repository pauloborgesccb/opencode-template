#!/usr/bin/env bash
# Orquestra o benchmark do Qwen4-35B-A3B: termina a IQ3_S (rodadas faltantes),
# conclui o download da Q4_K_XL e roda velocidade + 3 rodadas nela.
# Idempotente: pula rodada já arquivada (sobrevive a reboot, é só rodar de novo).
B="$HOME/bench"
G="$HOME/.lmstudio/models/unsloth/Qwen4-35B-A3B-GGUF"
Q4=Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf
Q4_SHA=df7f699db92f4950ec820c89925eb40d912ea6a4c3f0388610b37ffe8a9421e6

rodada() {  # $1 atalho  $2 destino  $3 n
  local d="$2"; mkdir -p "$d"
  [ -f "$d/speed-$1.txt" ] || { bash "$B/speed.sh" "$1" 3 && cp "$B/speed-$1".{txt,tsv} "$d/"; }
  for r in $(seq 1 "$3"); do
    [ -f "$d/resultado-r$r.txt" ] && continue
    echo "##### [$1] rodada $r/$3 #####"
    bash "$B/bench.sh" "$1" qwen4-35b-a3b
    cp "$B/resultado-$1.txt" "$d/resultado-r$r.txt"
    cp "$B/opencode-$1.log"  "$d/opencode-r$r.log"
  done
}

# download da Q4 em paralelo com o bench da IQ3_S (rede não disputa GPU)
( cd "$G" && for t in $(seq 1 10); do
    [ -f "$Q4.aria2" ] || [ ! -f "$Q4" ] || break
    aria2c -c -x16 -s16 -k32M --console-log-level=warn --summary-interval=0 --file-allocation=none \
      -d . -o "$Q4" "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/UD-Q4_K_XL/$Q4" && break
    sleep 30
  done ) > "$B/download-q4.log" 2>&1 &
DL=$!

rodada qwen4-35 "$B/rodada-qwen4-iq3" 3
wait $DL
echo "$Q4_SHA  $G/$Q4" | sha256sum -c || { echo "SHA da Q4_K_XL não bate"; exit 1; }
[ "${1:-}" = q4 ] && rodada qwen4-35q4 "$B/rodada-qwen4-q4" 3   # só após calibrar ncmoe da Q4
echo "##### FIM #####"
grep -H "PLACAR\|tempo_total_s" "$B"/rodada-qwen4-{iq3,q4}/resultado-r*.txt
