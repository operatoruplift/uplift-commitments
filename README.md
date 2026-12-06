# uplift commitments

A gno.land realm for Operator Uplift goal pools. People lock a testnet GRC20 commitment deposit on a shared goal. A verifier records one photo-proof verdict per person per day. After the deadline, anyone can settle, and each person pulls their own payout. Finishers get their deposit back plus a share of the deposits from people who missed. 4 percent of those missed deposits goes to the treasury.

This is a testnet commitment deposit. The token is a faucet token. No real funds.

Hackathon: [Gnome Tavern](https://dorahacks.io/hackathon/gnome-tavern/detail), deadline 18 Dec 2026 01:00 UTC. The app behind the goal is [Operator Uplift](https://operatoruplift.com).

## what existed before vs what is new

Before this repo, two pieces already existed.

The Operator Uplift app has more than 2,000 people who pick a goal and send a daily live photo. An AI reviewer checks the photo. That review lives off chain.

The same pool rules already exist in Solidity as `CommitmentEscrow` in [operatoruplift/uplift-avalanche](https://github.com/operatoruplift/uplift-avalanche). That contract is the spec for this realm: a 96/4 split, a 64 person cap, one verdict hash per person per day, and pull payments. It runs on EVM testnets. It does not run on gno.land.

What is new is the Gno realm. It follows that spec on gno.land, with a test GRC20, a `Render` function for gnoweb, gno tests, and a local walkthrough that settles a pool on `gnodev`. The photo review is still off chain. The realm only stores the verdict hash the verifier submits. It does not recompute the hash, and it does not look at the photo.

## how a pool works

1. The admin calls `Init` once, with a treasury address and a verifier address. That creates the test token `UPLIFT` (6 decimals) and registers it.
2. Anyone calls `OpenPool(goalId, deadline, requiredProofDays)`. The first call fixes the terms. Days are numbered `0` through `requiredProofDays - 1`.
3. A person mints test `UPLIFT`, approves the escrow address, and calls `CreateCommitment` with the same deadline. One address joins a pool once. A pool holds at most 64 deposits.
4. The verifier calls `RecordProof` with a verdict hash and a pass bit. The same day cannot be recorded twice, so a miss cannot be rewritten as a pass. Proofs are accepted until settlement, including after the deadline.
5. After the deadline, anyone calls `Settle`. Settle does not move tokens. It writes a pull payment for each person.
6. Each person calls `Claim` for themselves. Anyone may call `ClaimTreasury`. That pays the treasury address fixed at `Init`, never the caller.

A finisher is a person whose passed days are at least `requiredProofDays`.

## settlement

Missed deposits are the deposits of people who did not finish.

- Finishers get their own deposit back in full, plus a pro-rata share of 96 percent of the missed deposits. The share is weighted by each finisher's own deposit.
- 4 percent of the missed deposits, plus any integer-division dust, goes to the treasury.
- If everyone finishes, the missed total is zero. Finishers claim exactly what they deposited. The treasury receives nothing from that pool.
- If nobody finishes, there is no finisher to receive the 96 percent. Each person can claim 96 percent of their own deposit, and the treasury receives the rest. Funds are not stuck.

A worked example, which `./demo/walkthrough.sh` checks on a local chain: two people deposit 10 UPLIFT. One finishes. The other misses. The finisher claims 19.6. The other claims 0. The treasury receives 0.4.

## architecture

```
person
  Mint, Approve, CreateCommitment, Claim
        |
        v
gno.land/r/<namespace>/commitments
  test GRC20 (UPLIFT) registered at grc20reg
  pools, verdict hashes, pull payments
        |
        +-- verifier address --> RecordProof(hash, passed)
        +-- treasury address --> ClaimTreasury
        |
        v
gnoweb Render
  home lists pools
  pool/<goal id> shows people, days, and claimable amounts
```

The realm holds the token ledger because it created the token. Joining does not use that admin power to take tokens. `CreateCommitment` pulls with `RealmTeller.TransferFrom`, which spends an allowance the person granted to the escrow address. Claims pay from the escrow balance with `RealmTeller.Transfer`.

`Render(path string) string` is what gnoweb shows. `/` lists pools. `pool/<goal id>` is one pool.

## differences from the solidity spec

The economics match `CommitmentEscrow`. A few shapes change because this is Gno.

| Solidity | This realm |
| --- | --- |
| `bytes32` goal id | text id, 1 to 64 of `A-Za-z0-9_-.` |
| `bytes32` verdict hash | printable string, 1 to 128 characters |
| separate `MockUSDC` contract | `UPLIFT` is created inside this realm |
| `VERIFIER_ROLE` | one verifier address, which the admin can replace |
| uncapped public mint | faucet mint capped at 1,000,000 tokens per call |

The goal id is text so gnoweb and `gnokey` can show it. The realm stores the verdict string the verifier submits and does not hash it again.

## layout

| Path | What it is |
| --- | --- |
| `realms/commitments/` | the realm. Module path `gno.land/r/uplift/commitments` for local dev |
| `realms/commitments/filetests/` | golden filetest of a full settle |
| `demo/walkthrough.sh` | local chain: open, prove, settle, claim |
| `demo/index.html` | one-page explanation, with a link to gnoweb |
| `scripts/deploy-testnet.sh` | copy the realm under the deployer address and `addpkg` to onyx-1 |

On a shared network the module path has to be an address namespace, `gno.land/r/<g1 address>/commitments`. A name such as `uplift` is not a registered nym (those look like `nym-` plus letters and three digits), and this project must not look like an official gno.land package. The deploy script rewrites `gnomod.toml` in a temp copy. The source tree stays on `gno.land/r/uplift/commitments` so tests keep a stable import path.

## tests

Toolchain: gno v1.8.1, the same line as onyx-1 (`v1.8.1-rc.1`). The prebuilt `gno` binary needs a checkout of that tag for the standard library.

```sh
git clone --depth 1 --branch v1.8.1 https://github.com/gnolang/gno.git
export GNOROOT="$PWD/gno"
export PATH="$HOME/.gno/bin:$PATH"
# from a checkout of this repo
gno test ./realms/commitments
gno lint ./realms/commitments
gno fmt -diff ./realms/commitments
```

`gno test` runs the unit tests and `filetests/happy_filetest.gno`. The unit tests cover the 96/4 split, unequal deposits, everyone finishing, nobody finishing, dust to the treasury, a miss that cannot be flipped, a proof recorded after the deadline but before settle, verifier rotation, the 64 person cap, and the rejected calls (zero amount, terms mismatch, early settle, second claim). The filetest runs the same settle in a separate realm and checks the printed balances.

## local demo

```sh
export GNOROOT=/path/to/gno   # v1.8.1 checkout, if gno env does not already point at one
./demo/walkthrough.sh
```

The script creates five local keys (admin, treasury, verifier, alice, bob), starts `gnodev` with empty blocks if port 26657 is closed, and runs one pool. The local key password defaults to `demo-local-only`. The mnemonic is not printed. These keys are for the local chain only.

Then open:

- gnoweb home: http://127.0.0.1:8888/r/uplift/commitments
- the pool page printed at the end of the script
- `demo/index.html` in a browser, which links back to gnoweb

Chain id `dev`, remote `http://127.0.0.1:26657`.

`demo/walkthrough.webm` is a recording of the gnoweb pool after that script: the settled pool, Alice's 19.6 claim, and Bob's missed day.

`demo/hackathon-demo.mp4` is the submission video (2 minutes 14 seconds). It shows the live onyx realm, then a full commitment deposit lifecycle on that same testnet: open, join, a miss that cannot be flipped, settle, claim, and the treasury fee. Captions are on screen, with a voiceover.

## deploy on the testnet

The live realm is on onyx-1.

| | |
| --- | --- |
| realm path | `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments` |
| gnoweb | https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments |
| demo pool | https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-demo |
| chain id | `onyx-1` |
| remote | `https://rpc.onyx.testnets.gno.land:443` |

For this demo the same testnet address is the admin, the treasury, and the verifier. The pool `onyx-demo` has one deposit of 10 UPLIFT and one passed day (`onyx-demo-day-0`). The deadline is one day after the open, so it is not settled yet.

Transaction hashes, with the chain query for each:

| step | hash | query |
| --- | --- | --- |
| addpkg | `UjxpDQ2VnjzSoi51Ta6GTWBVy+FYsAca9fAwJ81LDLY=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x523c690d0d959e3cd2a22e754dae864d6055cbe158b0071af5f03027cd4b0cb6 |
| Init | `dA7tDXi0eBwfrdchHWVr/ypYNh+I0I2rF82/cZqPAMs=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x740eed0d78b4781c1fadd7211d656bff2a58361f88d08dab17cdbf719a8f00cb |
| OpenPool | `PsPex/ss4fkvM3aDck8+V0RQcBFd8OOVsvR6tTn4nTw=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x3ec3dec7fb2ce1f92f337683724f3e57445070115df0e395b2f47ab539f89d3c |
| Mint | `4bg8r+6AcVIR64rSttvTlYP2YyZJ5qbwBJEhh1uzIbY=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xe1b83cafee80715211eb8ad2b6dbd39583f6632649e6a6f0049121875bb321b6 |
| Approve | `4jEXuv9YG9lbWdtzp3z6kWVkwMHSoWGMEEGaiLS3ky4=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xe23117baff581bd95b59db73a77cfa916564c0c1d2a1618c10419a88b4b7932e |
| CreateCommitment | `D/ASR134qYDiIEfiw0CVn40TGoDGqeIKY2kKiwvMeks=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x0ff012475df8a980e22047e2c340959f8d131a80c6a9e20a63690a8b0bcc7a4b |
| RecordProof | `NhoAUvmgr5ZV3vIXNbc8on+8MlUe7ktLQ0qE8qdbAwM=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x361a0052f9a0af9655def21735b73ca27fbc32551eee4b4b434a84f2a75b0303 |

Onyx is the current testnet.

| | |
| --- | --- |
| chain id | `onyx-1` |
| remote | `https://rpc.onyx.testnets.gno.land:443` |
| faucet | https://faucet.gno.land (network onyx-1) |
| gnoweb | https://onyx.testnets.gno.land |

The faucet asks for a captcha, so a fresh key on this machine cannot fund itself. Create a key the owner controls, fund it, then run the script. Do not commit the mnemonic or the password.

```sh
gnokey add uplift-testnet
gnokey list
# request ugnot at https://faucet.gno.land for that g1 address, network onyx-1
export TESTNET_KEY=uplift-testnet
./scripts/deploy-testnet.sh
```

The script copies the realm without tests, sets the module path to `gno.land/r/<that address>/commitments`, and sends `addpkg`. If the balance is empty it prints the address and stops. After the package is enabled (give it a few seconds), initialize it:

```sh
gnokey maketx call \
  -pkgpath "gno.land/r/<address>/commitments" \
  -func Init \
  -args "<treasury g1>" \
  -args "<verifier g1>" \
  -gas-fee 80000ugnot -gas-wanted 25000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  uplift-testnet
```

The realm page is `https://onyx.testnets.gno.land/r/<address>/commitments`. A refused package is explained at `https://gpas.latest.testnets.gno.land`.

Calls use the same `-chainid` and `-remote`. `RecordProof` takes the goal id, the person, the day, the verdict string, and `true` or `false`.

## demo video script

About two minutes. Screen is the terminal, then gnoweb.

1. Title card, say: "Uplift commitments is a testnet pool for a shared goal. You lock a deposit. A verifier records each day. Finishers get their deposit back, plus a share of what other people missed."
2. Terminal. Run `gno test ./realms/commitments`. Say: "The tests cover the 96/4 split, a miss that cannot be flipped, and the 64 person cap."
3. Run `./demo/walkthrough.sh`. Say: "Alice and Bob each lock 10 test UPLIFT. The verifier passes both of Alice's days and misses Bob's second day. That miss cannot be rewritten."
4. When the script prints the deltas, say: "Alice claims 19.6. Bob claims 0. The treasury receives 0.4. The escrow is empty."
5. Open the gnoweb pool link the script prints. Show Bob's day 1 marked miss, Alice marked claimed at 19.600000 UPLIFT, and the treasury share 0.400000 UPLIFT.
6. Close on the home page. Say: "Testnet only. The token is a faucet deposit for this realm. It is not money."

## license

MIT. See `LICENSE`.
