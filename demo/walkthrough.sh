#!/usr/bin/env bash
# Local walkthrough for the uplift commitments realm.
# Creates local keys, boots gnodev if needed, then opens a pool, records
# proofs, settles, and claims. Testnet tokens only. No private key is printed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export PATH="${HOME}/.gno/bin:${PATH}"
PW="${DEMO_KEY_PASSWORD:-demo-local-only}"
REMOTE="${GNO_REMOTE:-http://127.0.0.1:26657}"
CHAIN="${GNO_CHAINID:-dev}"
PKG="gno.land/r/uplift/commitments"
WEB="http://127.0.0.1:8888/r/uplift/commitments"
SESSION="uplift-gnodev"

if ! command -v gno >/dev/null || ! command -v gnokey >/dev/null || ! command -v gnodev >/dev/null; then
  echo "install gno, gnokey, and gnodev first. see the README."
  exit 1
fi

root_line="$(gno env | sed -n 's/^GNOROOT="\(.*\)"$/\1/p')"
if [[ ! -d "${root_line}/gnovm/stdlibs" ]]; then
  echo "GNOROOT (${root_line}) has no stdlibs."
  echo "clone https://github.com/gnolang/gno at v1.8.1 and export GNOROOT to that clone."
  exit 1
fi
export GNOROOT="${GNOROOT:-$root_line}"

add_key() {
  local name="$1"
  if gnokey list 2>/dev/null | grep -E -q "[0-9]+\\. ${name} \\("; then
    return 0
  fi
  printf '%s\n%s\n' "$PW" "$PW" | gnokey add "$name" --insecure-password-stdin --nobackup >/dev/null
}

addr_of() {
  local name="$1"
  gnokey list | awk -v n="$name" '
    $0 ~ ("[0-9]+\\. " n " \\(") {
      for (i = 1; i <= NF; i++) if ($i ~ /^g1/) { print $i; exit }
    }
  '
}

qeval() {
  local expr="$1"
  gnokey query vm/qeval -data "${PKG}.${expr}" -remote "$REMOTE"
}

qeval_int() {
  qeval "$1" | sed -n 's/.*(\([0-9][0-9]*\) int64).*/\1/p' | head -1
}

call() {
  local key="$1"
  local func="$2"
  shift 2
  local args=()
  local a
  for a in "$@"; do
    args+=(-args "$a")
  done
  printf '%s\n' "$PW" | gnokey maketx call \
    -pkgpath "$PKG" \
    -func "$func" \
    "${args[@]}" \
    -gas-fee 100000ugnot \
    -gas-wanted 20000000 \
    -chainid "$CHAIN" \
    -remote "$REMOTE" \
    -insecure-password-stdin \
    "$key"
}

echo "creating local keys (password stays in this process, mnemonic is not printed)"
for name in uplift-admin uplift-treasury uplift-verifier uplift-alice uplift-bob; do
  add_key "$name"
done

ADMIN="$(addr_of uplift-admin)"
TREASURY="$(addr_of uplift-treasury)"
VERIFIER="$(addr_of uplift-verifier)"
ALICE="$(addr_of uplift-alice)"
BOB="$(addr_of uplift-bob)"
if [[ -z "$ADMIN" || -z "$TREASURY" || -z "$VERIFIER" || -z "$ALICE" || -z "$BOB" ]]; then
  echo "could not read a key address"
  gnokey list
  exit 1
fi

tmux_cmd() {
  if [[ -f /exec-daemon/tmux.portal.conf ]]; then
    tmux -f /exec-daemon/tmux.portal.conf "$@"
  else
    tmux "$@"
  fi
}

if ! curl -sf "${REMOTE}/status" >/dev/null; then
  echo "starting gnodev in tmux session ${SESSION}"
  if ! tmux_cmd has-session -t "=$SESSION" 2>/dev/null; then
    tmux_cmd new-session -d -s "$SESSION" -c "$ROOT" -- \
      "${SHELL:-bash}" -lc "export PATH=\"\$HOME/.gno/bin:\$PATH\"; export GNOROOT=\"${GNOROOT}\"; exec gnodev local -empty-blocks=true -home \"${HOME}/.config/gno\" ."
  fi
  for _ in $(seq 1 40); do
    if curl -sf "${REMOTE}/status" >/dev/null; then
      break
    fi
    sleep 1
  done
fi

if ! curl -sf "${REMOTE}/status" >/dev/null; then
  echo "gnodev did not answer at ${REMOTE}"
  exit 1
fi

echo "admin     ${ADMIN}"
echo "treasury  ${TREASURY}"
echo "verifier  ${VERIFIER}"
echo "alice     ${ALICE}"
echo "bob       ${BOB}"

ready="$(qeval 'Ready()' | sed -n 's/.*(//;s/ bool).*//p' | head -1 || true)"
if [[ "$ready" != "true" ]]; then
  echo "initializing the realm"
  call uplift-admin Init "$TREASURY" "$VERIFIER"
fi

now="$(qeval_int 'ChainTime()')"
if [[ -z "$now" ]]; then
  echo "could not read chain time"
  qeval 'ChainTime()'
  exit 1
fi
deadline="$((now + 40))"
goal="run-${now}"
deposit="10000000"
escrow="$(qeval 'EscrowAddress()' | sed -n 's/.*\(g1[0-9a-z]*\).*/\1/p' | head -1)"
if [[ -z "$escrow" ]]; then
  echo "could not read the escrow address"
  qeval 'EscrowAddress()'
  exit 1
fi

echo "opening ${goal} with deadline ${deadline} (chain time ${now})"
echo "escrow ${escrow}"
call uplift-admin OpenPool "$goal" "$deadline" "2"

alice_before="$(qeval_int "BalanceOf(\"${ALICE}\")")"
bob_before="$(qeval_int "BalanceOf(\"${BOB}\")")"
treasury_before="$(qeval_int "BalanceOf(\"${TREASURY}\")")"
escrow_before="$(qeval_int "BalanceOf(\"${escrow}\")")"
alice_before="${alice_before:-0}"
bob_before="${bob_before:-0}"
treasury_before="${treasury_before:-0}"
escrow_before="${escrow_before:-0}"

echo "alice and bob lock 10.000000 UPLIFT each"
for who in uplift-alice uplift-bob; do
  call "$who" Mint "$deposit"
  call "$who" Approve "$escrow" "$deposit"
  call "$who" CreateCommitment "$goal" "$deposit" "$deadline"
done

echo "verifier records two days. alice passes both. bob misses the second day."
call uplift-verifier RecordProof "$goal" "$ALICE" "0" "hash-alice-0" "true"
call uplift-verifier RecordProof "$goal" "$ALICE" "1" "hash-alice-1" "true"
call uplift-verifier RecordProof "$goal" "$BOB" "0" "hash-bob-0" "true"
call uplift-verifier RecordProof "$goal" "$BOB" "1" "hash-bob-1" "false"

alice_preview="$(qeval_int "PreviewClaimable(\"${goal}\", \"${ALICE}\")")"
bob_preview="$(qeval_int "PreviewClaimable(\"${goal}\", \"${BOB}\")")"
treasury_preview="$(qeval_int "PreviewTreasury(\"${goal}\")")"
echo "preview alice    ${alice_preview} (expect 19600000)"
echo "preview bob      ${bob_preview} (expect 0)"
echo "preview treasury ${treasury_preview} (expect 400000)"
if [[ "$alice_preview" != "19600000" || "$bob_preview" != "0" || "$treasury_preview" != "400000" ]]; then
  echo "preview did not match the 96/4 split"
  exit 1
fi

echo "waiting until chain time reaches ${deadline}"
for _ in $(seq 1 60); do
  now="$(qeval_int 'ChainTime()')"
  if [[ -n "$now" && "$now" -ge "$deadline" ]]; then
    break
  fi
  sleep 2
done
now="$(qeval_int 'ChainTime()')"
if [[ -z "$now" || "$now" -lt "$deadline" ]]; then
  echo "chain time ${now} did not reach ${deadline}. start gnodev with -empty-blocks=true."
  exit 1
fi

echo "settling and claiming"
call uplift-alice Settle "$goal"
call uplift-alice Claim "$goal"
call uplift-bob Claim "$goal"
call uplift-admin ClaimTreasury "$goal"

alice_bal="$(qeval_int "BalanceOf(\"${ALICE}\")")"
bob_bal="$(qeval_int "BalanceOf(\"${BOB}\")")"
treasury_bal="$(qeval_int "BalanceOf(\"${TREASURY}\")")"
escrow_bal="$(qeval_int "BalanceOf(\"${escrow}\")")"
alice_delta="$((alice_bal - alice_before))"
bob_delta="$((bob_bal - bob_before))"
treasury_delta="$((treasury_bal - treasury_before))"
escrow_delta="$((escrow_bal - escrow_before))"

echo "alice delta    ${alice_delta} (expect 19600000)"
echo "bob delta      ${bob_delta} (expect 0)"
echo "treasury delta ${treasury_delta} (expect 400000)"
echo "escrow delta   ${escrow_delta} (expect 0)"
echo "realm page     ${WEB}:pool/${goal}"

if [[ "$alice_delta" != "19600000" || "$bob_delta" != "0" || "$treasury_delta" != "400000" || "$escrow_delta" != "0" ]]; then
  echo "balances did not match the 96/4 split"
  exit 1
fi

echo "walkthrough ok"
gnokey query vm/qrender -data "${PKG}:pool/${goal}" -remote "$REMOTE" | sed -n '1,40p'
