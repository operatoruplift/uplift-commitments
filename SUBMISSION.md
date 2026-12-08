# gnome tavern submission

Paste sheet for https://dorahacks.io/hackathon/gnome-tavern/detail. Deadline 18 Dec 2026 01:00 UTC (18 Dec 2026 08:00 ICT).

## name

uplift commitments

## one-line hook

People who already prove a daily goal with a photo can lock a testnet commitment deposit on Gno, and a missed day cannot be rewritten.

## short description

A gno.land realm for Operator Uplift. People lock a testnet GRC20 commitment deposit on a shared goal. A verifier records one photo-proof verdict a day, and a miss cannot be rewritten as a pass. After the deadline anyone can settle. Each person claims their own amount: finishers get rewarded with their deposit back plus a share of missed deposits, and 4 percent of missed deposits goes to the treasury. Testnet only.

## description

Operator Uplift is a goal accountability app with more than 2,000 users. People pick a goal, send a daily live photo, and an AI reviewer checks it and shows its reasoning. The app already has the same pool rules in Solidity (`CommitmentEscrow` in operatoruplift/uplift-avalanche, public, MIT, verified on Avalanche Fuji with test USDC): a 96/4 split, a 64 person cap, one verdict a day, and a claim each person pulls.

For Gnome Tavern that rule is a Gno realm on the gno.land testnet. A pool has one deadline and a fixed number of proof days. People join with a test GRC20 commitment deposit. A verifier address records one verdict string per person per day. A missed day cannot be flipped to a pass. An unrecorded day is not a pass. After the deadline anyone can settle, and each person claims from the pool, so one claim never blocks another. `Render` is the gnoweb scoreboard. `PreviewClaimable` uses the same settlement math as `Settle`.

The photo stays off chain. The realm stores the verdict string and does not recompute it. This is testnet only. No real funds move. Public mainnet commitment deposits in the app are not open.

What existed before: the Operator Uplift app, the AI reviewer, and the Solidity escrow. What is new: the realm, the test GRC20, the scoreboard, the preview, and the gno tests. Judges should score the realm and its tests.

## why gno

The scoreboard is the realm. gnoweb renders `Render`, so the public record does not need another web server. Gno reads like Go, so the split is one function. The deposit is a registered test GRC20, pulled by allowance, not by the realm's admin power over the token.

## demo flow

1. Open https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments
2. `onyx-cycle` is settled. The only day is a miss. The person claimed 9.600000 UPLIFT. The treasury share of 0.400000 UPLIFT is claimed.
3. `onyx-demo` is ready to settle. Day 0 passed. Day 1 is open. Deadline 7 Dec 2026 17:15:27 UTC.
4. For the reward path in one sitting, run `./demo/walkthrough.sh`. Alice claims 19.6, Bob claims 0, the treasury receives 0.4. The preview matches those numbers before settle.

## impact

More than 2,000 people already use Operator Uplift and send a daily photo. They are not 2,000 on-chain users of this realm. The realm is the testnet record those reviews can point at.

## what's next

Point the existing reviewer at `RecordProof`. Keep the token on testnet until public commitment deposits are open in the app. They are not open.

## links

- Code: https://github.com/operatoruplift/uplift-commitments (private until the owner shares it)
- Realm: `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments` on onyx-1
- gnoweb: https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments
- Demo pool: https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-demo
- Settled miss: https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-cycle
- App: https://operatoruplift.com
- Solidity spec: https://github.com/operatoruplift/uplift-avalanche
- Video: `demo/hackathon-demo.mp4` (2 minutes 6 seconds). The hook is the first frame. The local scoreboard, the live onyx-cycle pool, and the light and dark page follow.
- Browser story: `demo/index.html`
- Tests: `gno test ./realms/commitments`

## before you submit

The hackathon requires a public code repository. This repo stays private until the owner shares it. Do not change visibility from an unattended run. Gno will not replace the package already at the live path. The onyx page is that deployed build. The scoreboard in this source is what local `gnodev` renders. The pool rules match.
