# gnome tavern submission notes

Paste sheet for https://dorahacks.io/hackathon/gnome-tavern/detail. Deadline 18 Dec 2026 01:00 UTC.

## name

uplift commitments

## short description

A gno.land realm for Operator Uplift goal pools. People lock a testnet GRC20 commitment deposit on a shared goal. A verifier records one photo-proof verdict per person per day, and a miss cannot be rewritten as a pass. After the deadline anyone can settle. Each person pulls their own payout: finishers get their deposit back plus a share of missed deposits, and 4 percent of missed deposits goes to the treasury. Testnet only.

## what to submit

- Public repo: https://origin.cursor.com/git/operator-uplift/uplift-commitments.git (MIT). Origin leaves it private until the owner shares it. README explains what it does and how to use it.
- Realm: `gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments` on onyx-1. gnoweb: https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments . The demo pool is https://onyx.testnets.gno.land/r/g1n658p8qjgzukct944h4xcphkueah8v5646gspy/commitments:pool/onyx-demo . Local tests still use `gno.land/r/uplift/commitments`.
- Demo video: `demo/hackathon-demo.mp4` (2 minutes 14 seconds). It shows the live onyx realm and a full commitment deposit lifecycle. `./demo/walkthrough.sh` is the local chain version. The spoken script is in the README.
- Tests: `gno test ./realms/commitments`

## still needed from the owner

The onyx realm is deployed and the `onyx-demo` pool has one deposit and one recorded proof. Settlement waits until the deadline, about one day after the open.

Origin keeps a published repo private until the owner shares it. The hackathon needs a public repo, so the owner turns on public access or mirrors the repo to a public host.
