#!/usr/bin/env bash
# Deploy the commitments realm to the current gno.land testnet (onyx-1).
# Uses the key named by TESTNET_KEY (default: uplift-testnet).
# The script never prints a mnemonic. It refuses to run with an empty balance.
#
# Before the first run:
#   1. install gno v1.8.1 and set GNOROOT to a matching gnolang/gno checkout
#   2. gnokey add uplift-testnet
#   3. request ugnot at https://faucet.gno.land for that g1 address, network onyx-1
#   4. ./scripts/deploy-testnet.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export PATH="${HOME}/.gno/bin:${PATH}"
KEY="${TESTNET_KEY:-uplift-testnet}"
KEY_HOME="${TESTNET_KEY_HOME:-$ROOT/.testnet-keybase}"
REMOTE="${TESTNET_REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
CHAIN="${TESTNET_CHAINID:-onyx-1}"
PW="${TESTNET_KEY_PASSWORD:-}"
if [[ -z "$PW" && -f "$KEY_HOME/passphrase" ]]; then
  PW="$(<"$KEY_HOME/passphrase")"
fi

if ! command -v gnokey >/dev/null; then
  echo "gnokey is not on PATH"
  exit 1
fi

if ! gnokey list -home "$KEY_HOME" 2>/dev/null | grep -E -q "[0-9]+\\. ${KEY} \\("; then
  echo "no local key named ${KEY} in ${KEY_HOME}."
  echo "create one there, then fund it from the faucet. do not commit the mnemonic."
  echo "  gnokey add ${KEY} -home ${KEY_HOME}"
  echo "  gnokey list -home ${KEY_HOME}"
  echo "  open https://faucet.gno.land and request ugnot for that g1 address on ${CHAIN}"
  exit 1
fi

ADDR="$(gnokey list -home "$KEY_HOME" | awk -v n="$KEY" '
  $0 ~ ("[0-9]+\\. " n " \\(") {
    for (i = 1; i <= NF; i++) if ($i ~ /^g1/) { print $i; exit }
  }
')"
if [[ -z "$ADDR" ]]; then
  echo "could not read the address for ${KEY}"
  exit 1
fi

PKG="gno.land/r/${ADDR}/commitments"
echo "key     ${KEY}"
echo "address ${ADDR}"
echo "pkg     ${PKG}"
echo "chain   ${CHAIN}"
echo "remote  ${REMOTE}"

bal="$(gnokey query "bank/balances/${ADDR}" -remote "$REMOTE" || true)"
echo "balance:"
echo "$bal"
ugnot="$(printf '%s\n' "$bal" | sed -n \
  -e 's/.*"amount":"\([0-9][0-9]*\)".*/\1/p' \
  -e 's/.*"\([0-9][0-9]*\)ugnot".*/\1/p' | head -1)"
if [[ -z "$ugnot" || "$ugnot" == "0" ]]; then
  echo
  echo "the key has no ugnot yet. request testnet ugnot, then rerun this script."
  echo "  faucet: https://faucet.gno.land"
  echo "  network: ${CHAIN}"
  echo "  address: ${ADDR}"
  echo
  echo "after the faucet pays, the deploy command this script runs is:"
  echo "  gnokey maketx addpkg -pkgpath ${PKG} -pkgdir <copy of realms/commitments> \\"
  echo "    -gas-fee 1000000ugnot -gas-wanted 10000000 -max-deposit 8000000ugnot \\"
  echo "    -chainid ${CHAIN} -remote ${REMOTE} ${KEY}"
  exit 1
fi

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/commitments"
for f in realms/commitments/*.gno; do
  base="$(basename "$f")"
  case "$base" in
    *_test.gno) continue ;;
  esac
  cp "$f" "$stage/commitments/$base"
done
cat > "$stage/commitments/gnomod.toml" << EOF
module = "${PKG}"
gno = "0.9"
EOF

echo "publishing ${PKG}"
if [[ -n "$PW" ]]; then
  printf '%s\n' "$PW" | gnokey maketx addpkg \
    -pkgpath "$PKG" \
    -pkgdir "$stage/commitments" \
    -gas-fee 100000ugnot \
    -gas-wanted 45000000 \
    -max-deposit 20000000ugnot \
    -chainid "$CHAIN" \
    -remote "$REMOTE" \
    -home "$KEY_HOME" \
    -insecure-password-stdin \
    "$KEY"
else
  gnokey maketx addpkg \
    -pkgpath "$PKG" \
    -pkgdir "$stage/commitments" \
    -gas-fee 100000ugnot \
    -gas-wanted 45000000 \
    -max-deposit 20000000ugnot \
    -chainid "$CHAIN" \
    -remote "$REMOTE" \
    -home "$KEY_HOME" \
    "$KEY"
fi

echo
echo "realm page: https://onyx.testnets.gno.land/r/${ADDR}/commitments"
echo "give the package a few seconds, then initialize it:"
echo "  gnokey maketx call -pkgpath ${PKG} -func Init \\"
echo "    -args <treasury g1 address> -args <verifier g1 address> \\"
echo "    -gas-fee 200000ugnot -gas-wanted 8000000 \\"
echo "    -chainid ${CHAIN} -remote ${REMOTE} ${KEY}"
echo "tx lookup: https://onyx.testnets.gno.land/r/${ADDR}/commitments"
