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

1. Open the realm: https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments
2. Open [`tavern-cycle`](https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments:pool/tavern-cycle). One required day was recorded as a miss. The pool is settled. The person claimed 9.600000 UPLIFT. The treasury share of 0.400000 UPLIFT is claimed. Every step has a transaction hash below.
3. Open [`tavern-demo`](https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments:pool/tavern-demo). One person locked 10 UPLIFT. Day 0 passed (`tavern-demo-day-0-pass`). Day 1 is not recorded yet. The deadline is 31 Dec 2026, 16:59:59 UTC. Until a pass is recorded for day 1, that day does not count, because an open day is not a pass.

On a local chain, one sitting:

1. `./demo/walkthrough.sh`
2. Alice and Bob each lock 10 test UPLIFT on a two-day goal.
3. The verifier passes both of Alice's days and misses Bob's second day. A second record of that day aborts.
4. Before settle, `PreviewClaimable` and `PreviewTreasury` already show 19.6, 0, and 0.4.
5. Anyone settles. Alice claims and gets rewarded. Bob claims 0. The treasury receives 0.4. The escrow delta is 0.

`demo/index.html` is the same story in the browser, in light and in dark. It links to the live realm.

`demo/hackathon-demo.mp4` is 2 minutes 6 seconds. The first frame is the hook. Then the local gnoweb scoreboard, a live settled pool, and the browser page in light and dark. The video was recorded on 6 Dec 2026 against the first testnet deploy (`gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments`, pools `onyx-cycle` and `onyx-demo`). The same code was redeployed on 15 Dec 2026 under the address above, with the same pool flow. The realm to judge is the one in this README.

## impact

Operator Uplift has 7,150 accounts. They pick a goal and send a daily live photo. They are app accounts, not 7,150 addresses on this realm. The realm is the public testnet record those reviews can point at: one verdict string a day, and a commitment deposit under the same 96/4 rule as the Solidity escrow.

The token is a test GRC20 that anyone can mint from the realm, on testnet and on mainnet, so it has no market value and no real funds move. Public commitment deposits in the Operator Uplift app are not open.

## what's next

The reviewer that already checks photos can call `RecordProof` with the verdict string, one day at a time. The app keeps the photo. The realm keeps the hash and the deposit rule.

Gnome Tavern now asks for a gno.land mainnet deployment, so this realm ships to mainnet (chain `gnoland-1`) under the same address as the testnet build. The mainnet token is the same mintable test GRC20, with no market value. A mainnet realm does not open real money deposits in the app. Those stay closed until they are announced in the app.

The onyx realm at the address above is the deployed testnet build from this source. Gno does not replace a package that already exists, so a later change ships under a new path.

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
| realm | `gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments` |
| gnoweb | https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments |
| escrow | `g1z48ff9002kuc7h5j50rvqrt64qjdhyyak62x64` |
| admin, treasury, verifier | `g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f` |
| token key | `gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments.UPLIFT` |

For this demo the same testnet address is the admin, the treasury, and the verifier. Supply is 20 UPLIFT. The escrow holds the 10 UPLIFT locked in `tavern-demo`. The other 10 is the `tavern-cycle` claim of 9.6 plus the treasury share of 0.4, both received by that same address.

| pool | state on 15 Dec 2026 |
| --- | --- |
| `tavern-demo` | open. Deadline 31 Dec 2026 16:59:59 UTC. 10 UPLIFT, 1 person, 2 proof days, day 0 pass, day 1 not recorded yet. |
| `tavern-cycle` | settled, nobody finished. Deadline 15 Dec 2026 03:03:05 UTC. 1 proof day, recorded miss `tavern-cycle-day-0-miss`. Claimed 9.6. Treasury 0.4 claimed. |

Every transaction of this deployment, with the chain query for each:

| step | hash | query |
| --- | --- | --- |
| addpkg | `nnvF+w8ayYFOJjYp3MdnybvkmyKZPdbGvRiIpzka0JI=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x9e7bc5fb0f1ac9814e263629dcc767c9bbe49b22993dd6c6bd1888a7391ad092 |
| Init | `pEVw/piKp7MJVdqPn5QwD8PtNdQhxMrvaMJFxLUjTNQ=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xa44570fe988aa7b30955da8f9f94300fc3ed35d421c4caef68c245c4b5234cd4 |
| Mint | `fqRrSNRd//133MMgZ4/NMGNkT35cO79c+oGG1CemQ4w=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x7ea46b48d45dfffd77dcc320678fcd3063644f7e5c3bbf5cfa8186d427a6438c |
| Approve | `PGzFs+JHR8WrIHpl7VNCK3Zf3pS/+C4stVrLcKkhDQI=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x3c6cc5b3e24747c5ab207a65ed53422b765fde94bff82e2cb55acb70a9210d02 |
| OpenPool-cycle | `gD+cxRhhkfB6FJvF1zIfxZIJ/ZdfSAcVx4Esr9eWRZQ=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x803f9cc5186191f07a149bc5d7321fc59209fd975f480715c7812cafd7964594 |
| Join-cycle | `cYapo6zzp2g+uSH2oG2ULsZIh9xd9QEHjVJZ7PgE7o4=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x7186a9a3acf3a7683eb921f6a06d942ec64887dc5df501078d5259ecf804ee8e |
| Proof-cycle | `t8nmLRY7O++JaNumiiR7NFF/nCGAzwKFh48FEYQ9qEE=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xb7c9e62d163b3bef8968dba68a247b34517f9c2180cf0285878f0511843da841 |
| OpenPool-demo | `yYOnnGWVnOSgNrC6OpeqpF2YOuVFPvxdnlFpP8dIchA=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xc983a79c65959ce4a036b0ba3a97aaa45d983ae5453efc5d9e51693fc7487210 |
| Join-demo | `uI6fNYmGulygzaq6oWsZxGf2lhBWTyToWZ6kKdJLcQs=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xb88e9f358986ba5ca0cdaabaa16b19c467f69610564f24e8599ea429d24b710b |
| Proof-demo | `/6hu+qBmXOZLZsw66W5mHgF4t8dXby8pMCyFPMdd77I=` | https://rpc.onyx.testnets.gno.land/tx?hash=0xffa86efaa0665ce64b66cc3ae96e661e0178b7c7576f2f29302c853cc75defb2 |
| Settle-cycle | `cZ77AQRWAnQcwtI0WvvKbAPkgrJqopFbSKASyu8S3M0=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x719efb01045602741cc2d2345afbca6c03e482b26aa2915b48a012caef12dccd |
| Claim-cycle | `YS6elnCb70muQQwAKwxCrywRm7HtMtMi/4xKe5I+9Ws=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x612e9e96709bef49ae410c002b0c42af2c119bb1ed32d322ff8c4a7b923ef56b |
| ClaimTreasury-cycle | `Z1I8D7J9aUw1Bx7uStU57MA/bXeHBxYAuZYUKm9+4Lo=` | https://rpc.onyx.testnets.gno.land/tx?hash=0x67523c0fb27d694c35071eee4ad539ecc03f6d7787071600b996142a6f7ee0ba |

An earlier deploy of the same code, made on 6 Dec 2026, is still live at `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments`. Its key was not kept, so this build was redeployed under a new address on 15 Dec 2026.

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

## deploy on mainnet

Gnome Tavern requires the build on gno.land mainnet. Chain id `gnoland-1`, remote `https://rpc.gno.land:443`, gnoweb https://gno.land.

The mainnet path is `gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments`, the same address as the testnet build. Mainnet paths are permanent, and deploying locks a storage deposit on top of the gas fee.

```sh
TESTNET_REMOTE=https://rpc.gno.land:443 TESTNET_CHAINID=gnoland-1 ./scripts/deploy-testnet.sh
```

Then call `Init` with the treasury and verifier addresses, and add the mainnet link to the top of the hackathon entry.

## license

MIT. See `LICENSE`.
