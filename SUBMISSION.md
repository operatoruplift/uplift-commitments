# gnome tavern submission

Paste sheet for https://dorahacks.io/hackathon/gnome-tavern/detail. Deadline 18 Dec 2026 01:00 UTC (18 Dec 2026 08:00 ICT).

## name

uplift commitments

## one-line hook

People who already prove a daily goal with a photo can lock a commitment deposit on Gno, and a missed day cannot be rewritten.

## short description

A gno.land realm for Operator Uplift. People lock a test GRC20 commitment deposit on a shared goal. A verifier records one photo-proof verdict a day, and a miss cannot be rewritten as a pass. After the deadline anyone can settle. Each person claims their own amount: finishers get rewarded with their deposit back plus a share of missed deposits, and 4 percent of missed deposits goes to the treasury. The token is a mintable test token with no market value.

## description

Operator Uplift is a goal accountability app with 7,150 accounts. People pick a goal, send a daily live photo, and an AI reviewer checks it and shows its reasoning. The app already has the same pool rules in Solidity (`CommitmentEscrow` in operatoruplift/uplift-avalanche, public, MIT, verified on Avalanche Fuji with test USDC): a 96/4 split, a 64 person cap, one verdict a day, and a claim each person pulls.

For Gnome Tavern that rule is a Gno realm, live on the gno.land testnet and shipping to gno.land mainnet under the same address. A pool has one deadline and a fixed number of proof days. People join with a test GRC20 commitment deposit. A verifier address records one verdict string per person per day. A missed day cannot be flipped to a pass. An unrecorded day is not a pass. After the deadline anyone can settle, and each person claims from the pool, so one claim never blocks another. `Render` is the gnoweb scoreboard. `PreviewClaimable` uses the same settlement math as `Settle`.

The photo stays off chain. The realm stores the verdict string and does not recompute it. The deposit token is a test GRC20 that anyone can mint from the realm, so no real funds move. Public commitment deposits in the Operator Uplift app are not open.

What existed before: the Operator Uplift app, the AI reviewer, and the Solidity escrow. What is new: the realm, the test GRC20, the scoreboard, the preview, and the gno tests. Judges should score the realm and its tests.

## why gno

The scoreboard is the realm. gnoweb renders `Render`, so the public record does not need another web server. Gno reads like Go, so the split is one function. The deposit is a registered test GRC20, pulled by allowance, not by the realm's admin power over the token.

## demo flow

1. Open https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments
2. `tavern-cycle` is settled. The only day is a recorded miss. The person claimed 9.600000 UPLIFT. The treasury share of 0.400000 UPLIFT is claimed. Every step has a transaction hash in the README.
3. `tavern-demo` is open until 31 Dec 2026 16:59:59 UTC. Day 0 passed. Day 1 is not recorded yet, and an open day is not a pass.
4. For the reward path in one sitting, run `./demo/walkthrough.sh`. Alice claims 19.6, Bob claims 0, the treasury receives 0.4. The preview matches those numbers before settle.

## impact

7,150 accounts already use Operator Uplift and send a daily photo. They are app accounts, not 7,150 on-chain users of this realm. The realm is the public record those reviews can point at.

## what's next

Point the existing reviewer at `RecordProof`, so each daily verdict lands on the scoreboard. Public commitment deposits in the app stay closed until they are announced there.

## links

- Code: https://github.com/operatoruplift/uplift-commitments (public, MIT)
- Testnet realm: `gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments` on onyx-1
- Testnet gnoweb: https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments
- Open pool: https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments:pool/tavern-demo
- Settled pool: https://onyx.testnets.gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments:pool/tavern-cycle
- Mainnet realm: `gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments` on gnoland-1 (added after the mainnet deploy)
- App: https://operatoruplift.com
- Solidity spec: https://github.com/operatoruplift/uplift-avalanche
- Video: https://github.com/operatoruplift/uplift-commitments/blob/main/demo/hackathon-demo.mp4 (2 minutes 6 seconds). It was recorded on 6 Dec 2026 against the first testnet deploy of the same code (`gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments`). The pool flow is the same.
- Browser story: `demo/index.html`
- Tests: `gno test ./realms/commitments`

## after the mainnet deploy

At the top of the DoraHacks build Details, add:

Mainnet deployment link: https://gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments
Mainnet realm or package path: gno.land/r/g1s0stkgw539yym4u3vvz5jeyhca77l9a9vnk57f/commitments
