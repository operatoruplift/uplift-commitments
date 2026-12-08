# uplift commitments

People who already prove a daily goal with a photo can lock a testnet commitment deposit on Gno, and a missed day cannot be rewritten.

Hackathon: [Gnome Tavern](https://dorahacks.io/hackathon/gnome-tavern/detail), deadline 18 Dec 2026 01:00 UTC. The app is [Operator Uplift](https://operatoruplift.com).

## the problem

People set a goal, miss a few days, and the goal disappears into a notes app. Operator Uplift already asks for a daily live photo. An AI reviewer checks the photo and shows its reasoning. That review lives off chain.

A shared pool makes the follow-through concrete. Everyone locks the same kind of commitment deposit, under one deadline, for the same number of proof days. The verifier records one verdict a day. A miss cannot be rewritten as a pass. After the deadline, anyone can settle, and each person claims for themselves.

## why gno

Gno reads like Go, so the 96/4 split is one function a reviewer can check. The realm renders itself: `Render` is the public scoreboard, and gnoweb shows it without a separate web server. The commitment deposit is a test GRC20 registered with `grc20reg`. Joining spends an allowance the person granted. The realm does not use its token admin power to take deposits.

The same pool rules already exist in Solidity as `CommitmentEscrow` in [operatoruplift/uplift-avalanche](https://github.com/operatoruplift/uplift-avalanche). That contract is verified on Avalanche Fuji with test USDC. This repository is that rule as a Gno realm. The photo stays off chain. The realm stores the verdict string the verifier submits and does not recompute it.

## architecture

```mermaid
flowchart TD
  person[Person]
  verifier[Verifier address]
  realm["commitments realm"]
  token["UPLIFT test GRC20"]
  web["gnoweb Render"]
  person -->|"Mint, Approve, CreateCommitment, Claim"| realm
  verifier -->|"RecordProof, one verdict a day"| realm
  realm --> token
  realm --> web
  anyone[Anyone] -->|"Settle, then ClaimTreasury"| realm
```

The realm holds the token ledger because it created the token. `CreateCommitment` pulls with `RealmTeller.TransferFrom`. Claims send from the escrow balance with `RealmTeller.Transfer`. `Settle` and the scoreboard preview share `computeSettlement`, so the page and the claim amounts are the same math. `ClaimTreasury` sends to the treasury address fixed at `Init`, never to the caller.

`Render(path string) string` is the gnoweb page. `/` lists pools. `pool/<goal id>` is the scoreboard: status, a day strip, what each person would claim, and the verdict strings in fenced blocks. User-derived verdicts go through `gno.land/p/nt/markdown/sanitize/v0`, so a verdict cannot break the page.

## demo flow

On the live testnet:

1. Open the realm: https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments
2. Open [`onyx-cycle`](https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-cycle). One required day was recorded as a miss. The pool is settled. The person claimed 9.600000 UPLIFT. The treasury share of 0.400000 UPLIFT is claimed.
3. Open [`onyx-demo`](https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-demo). One person locked 10 UPLIFT. Day 0 passed (`onyx-demo-day-0`). Day 1 was never recorded. The deadline was 7 Dec 2026, 17:15:27 UTC, so the pool is ready to settle. An open day is not a pass.

On a local chain, one sitting:

1. `./demo/walkthrough.sh`
2. Alice and Bob each lock 10 test UPLIFT on a two-day goal.
3. The verifier passes both of Alice's days and misses Bob's second day. A second record of that day aborts.
4. Before settle, `PreviewClaimable` and `PreviewTreasury` already show 19.6, 0, and 0.4.
5. Anyone settles. Alice claims and gets rewarded. Bob claims 0. The treasury receives 0.4. The escrow delta is 0.

`demo/index.html` is the same story in the browser, in light and in dark. It links to the live realm.

`demo/hackathon-demo.mp4` is 2 minutes 6 seconds. The first frame is the hook. Then the local gnoweb scoreboard, the live `onyx-cycle` pool, and the browser page in light and dark.

## impact

Operator Uplift has more than 2,000 users. They pick a goal and send a daily live photo. They are app users, not 2,000 addresses on this realm. The realm is the public testnet record those reviews can point at: one verdict string a day, and a commitment deposit under the same 96/4 rule as the Solidity escrow.

This is testnet only. The token is a faucet token. No real funds move. Public mainnet commitment deposits in the app are not open.

## what's next

The reviewer that already checks photos can call `RecordProof` with the verdict string, one day at a time. The app keeps the photo. The realm keeps the hash and the deposit rule.

A mainnet realm comes only after those public deposits are actually open. Until then the token stays a testnet faucet token.

The onyx realm is the deployed build. Gno does not replace a package that already exists, and the owner key is not in this repo. The scoreboard and the settlement preview in this source are what `gnodev` renders. The live page is the render that was published with the transactions below. The pool rules are the same.

## how a pool works

1. The admin calls `Init` once, with a treasury address and a verifier address. That creates the test token `UPLIFT` (6 decimals) and registers it.
2. Anyone calls `OpenPool(goalId, deadline, requiredProofDays)`. The first call fixes the terms. Days are numbered `0` through `requiredProofDays - 1`.
3. A person mints test `UPLIFT`, approves the escrow address, and calls `CreateCommitment` with the same deadline. One address joins a pool once. A pool holds at most 64 deposits.
4. The verifier calls `RecordProof` with a verdict string and a pass bit. The same day cannot be recorded twice, so a miss cannot be rewritten as a pass. Proofs are accepted until settlement, including after the deadline. Anyone can settle at the deadline, which freezes further proofs.
5. After the deadline, anyone calls `Settle`. Settle does not move tokens. It writes a claim for each person.
6. Each person calls `Claim` for themselves. Anyone may call `ClaimTreasury`. That sends to the treasury address fixed at `Init`, never the caller.

A finisher is a person whose passed days are at least `requiredProofDays`. An unrecorded day is not a pass.

## settlement

Missed deposits are the deposits of people who did not finish.

- Finishers get their own deposit back in full, plus a pro-rata share of 96 percent of the missed deposits. The share is weighted by each finisher's own deposit. That is how finishers get rewarded.
- 4 percent of the missed deposits, plus any integer-division dust, goes to the treasury.
- If everyone finishes, the missed total is zero. Finishers claim exactly what they deposited. The treasury receives nothing from that pool.
- If nobody finishes, there is no finisher to receive the 96 percent. Each person can claim 96 percent of their own deposit, and the treasury receives the rest. Funds are not stuck.
- If nobody joined, settlement writes zeros.

A worked example, which `./demo/walkthrough.sh` checks on a local chain: two people deposit 10 UPLIFT. One finishes. The other misses. The finisher claims 19.6. The other claims 0. The treasury receives 0.4.

Before `Settle`, `PreviewClaimable` and `PreviewTreasury` use the same function. After `Settle`, the preview reads the stored claims.

## live on onyx

Chain id `onyx-1`. Remote `https://rpc.onyx.testnets.gno.land:443`.

| | |
| --- | --- |
| realm | `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments` |
| gnoweb | https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments |
| escrow | `g1gg4tcn8uc4cvj9sh25t670yzc2hzxsz6mrdzkj` |
| admin, treasury, verifier | `g1n658p8qjgzukct944h4xcphkueah8v5646gspy` |
| token key | `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments.UPLIFT` |

For this demo the same testnet address is the admin, the treasury, and the verifier. Supply is 20 UPLIFT. The escrow still holds the 10 UPLIFT locked in `onyx-demo`. The other 10 is the `onyx-cycle` claim of 9.6 plus the treasury share of 0.4, both received by that same address.

| pool | state on 8 Dec 2026 |
| --- | --- |
| `onyx-demo` | ready to settle. Deadline 7 Dec 2026 17:15:27 UTC. 10 UPLIFT, 1 person, 2 proof days, day 0 pass, day 1 open. |
| `onyx-cycle` | settled, nobody finished. Deadline 6 Dec 2026 17:34:53 UTC. 1 proof day, recorded miss `onyx-cycle-miss`. Claimed 9.6. Treasury 0.4 claimed. |

Transaction hashes for the first pool, with the chain query for each:

| step | hash | query |
| --- | --- | --- |
| addpkg | `UjxpDQ2VnjzSoi51Ta6GTWBVy+FYsAca9fAwJ81LDLY=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x523c690d0d959e3cd2a22e754dae864d6055cbe158b0071af5f03027cd4b0cb6 |
| Init | `dA7tDXi0eBwfrdchHWVr/ypYNh+I0I2rF82/cZqPAMs=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x740eed0d78b4781c1fadd7211d656bff2a58361f88d08dab17cdbf719a8f00cb |
| OpenPool | `PsPex/ss4fkvM3aDck8+V0RQcBFd8OOVsvR6tTn4nTw=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x3ec3dec7fb2ce1f92f337683724f3e57445070115df0e395b2f47ab539f89d3c |
| Mint | `4bg8r+6AcVIR64rSttvTlYP2YyZJ5qbwBJEhh1uzIbY=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xe1b83cafee80715211eb8ad2b6dbd39583f6632649e6a6f0049121875bb321b6 |
| Approve | `4jEXuv9YG9lbWdtzp3z6kWVkwMHSoWGMEEGaiLS3ky4=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xe23117baff581bd95b59db73a77cfa916564c0c1d2a1618c10419a88b4b7932e |
| CreateCommitment | `D/ASR134qYDiIEfiw0CVn40TGoDGqeIKY2kKiwvMeks=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x0ff012475df8a980e22047e2c340959f8d131a80c6a9e20a63690a8b0bcc7a4b |
| RecordProof | `NhoAUvmgr5ZV3vIXNbc8on+8MlUe7ktLQ0qE8qdbAwM=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x361a0052f9a0af9655def21735b73ca27fbc32551eee4b4b434a84f2a75b0303 |

`onyx-cycle` is later state on the same realm. Its result is the pool page above. This README does not invent a transaction hash for it.

## what existed before

Before this repo, two pieces already existed.

The Operator Uplift app, the daily photo, and the AI reviewer. The Solidity escrow in `operatoruplift/uplift-avalanche`: a 96/4 split, a 64 person cap, one verdict per person per day, and claims each person pulls. It runs on Avalanche Fuji. It does not run on gno.land.

What is new is the Gno realm: the test GRC20, `Render`, the settlement preview, the gno tests, and the local walkthrough.

## differences from the solidity spec

The economics match `CommitmentEscrow`. A few shapes change because this is Gno.

| Solidity | This realm |
| --- | --- |
| `bytes32` goal id | text id, 1 to 64 of `A-Za-z0-9_-.` |
| `bytes32` verdict hash | printable string, 1 to 128 characters |
| separate `MockUSDC` contract | `UPLIFT` is created inside this realm |
| `VERIFIER_ROLE` | one verifier address, which the admin can replace |
| uncapped public mint | faucet mint capped at 1,000,000 tokens per call |

## layout

| Path | What it is |
| --- | --- |
| `realms/commitments/` | the realm. Module path `gno.land/r/uplift/commitments` for local dev |
| `realms/commitments/filetests/` | golden filetest of a full settle |
| `demo/walkthrough.sh` | local chain: open, prove, preview, settle, claim |
| `demo/index.html` | the story in the browser, light and dark |
| `demo/hackathon-demo.mp4` | the submission video |
| `scripts/deploy-testnet.sh` | copy the realm under the deployer address and `addpkg` to onyx-1 |

On a shared network the module path has to be an address namespace, `gno.land/r/<g1 address>/commitments`. The deploy script rewrites `gnomod.toml` in a temp copy. The source tree stays on `gno.land/r/uplift/commitments` so tests keep a stable import path. The name does not use a Gno prefix.

## tests

Toolchain: gno v1.8.1, the same line as onyx-1 (`v1.8.1-rc.1`). The prebuilt `gno` binary needs a checkout of that tag for the standard library.

```sh
git clone --depth 1 --branch v1.8.1 https://github.com/gnolang/gno.git
export GNOROOT="$PWD/gno"
export PATH="$HOME/.gno/bin:$PATH"
gno test ./realms/commitments
gno lint ./realms/commitments
gno fmt -diff ./realms/commitments
```

`gno test` runs the unit tests and `filetests/happy_filetest.gno`. Coverage includes the 96/4 split, unequal deposits, everyone finishing, nobody finishing, an empty pool, dust to the treasury, a three-way split that does not divide evenly, a miss that cannot be flipped, a pass that cannot be flipped to a miss, a proof recorded after the deadline but before settle, an unrecorded day counting as not passed, verifier rotation, the 64 person cap, two pools that do not share claims, preview matching settle, hostile verdicts staying inside fenced blocks, mint and transfer edges, and the rejected calls.

## local demo

```sh
export GNOROOT=/path/to/gno
./demo/walkthrough.sh
```

The script creates five local keys (admin, treasury, verifier, alice, bob), starts `gnodev` with empty blocks if port 26657 is closed, and runs one pool. The local key password defaults to `demo-local-only`. The mnemonic is not printed. These keys are for the local chain only.

Then open:

- gnoweb home: http://127.0.0.1:8888/r/uplift/commitments
- the pool page printed at the end of the script
- `demo/index.html` in a browser

Chain id `dev`, remote `http://127.0.0.1:26657`.

## deploy on the testnet

Onyx is the current testnet. Faucet: https://faucet.gno.land (network onyx-1). The faucet asks for a captcha, so a fresh key on this machine cannot fund itself. Create a key the owner controls, fund it, then run the script. Do not commit the mnemonic or the password.

```sh
gnokey add uplift-testnet
# request ugnot at https://faucet.gno.land for that g1 address, network onyx-1
export TESTNET_KEY=uplift-testnet
./scripts/deploy-testnet.sh
```

A package path that already exists cannot be replaced. The live realm stays the deployed build. A newer scoreboard would be a new path, after `Init`, and would not carry the pools above.

Calls use `-chainid onyx-1` and `-remote https://rpc.onyx.testnets.gno.land:443`. `RecordProof` takes the goal id, the person, the day, the verdict string, and `true` or `false`.

## license

MIT. See `LICENSE`.
