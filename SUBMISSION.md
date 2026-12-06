# gnome tavern submission notes

Paste sheet for https://dorahacks.io/hackathon/gnome-tavern/detail. Deadline 18 Dec 2026 01:00 UTC.

## name

uplift commitments

## short description

A gno.land realm for Operator Uplift goal pools. People lock a testnet GRC20 commitment deposit on a shared goal. A verifier records one photo-proof verdict per person per day, and a miss cannot be rewritten as a pass. After the deadline anyone can settle. Each person pulls their own payout: finishers get their deposit back plus a share of missed deposits, and 4 percent of missed deposits goes to the treasury. Testnet only.

## what to submit

- Public repo: https://origin.cursor.com/git/operator-uplift/uplift-commitments.git (MIT). Origin leaves it private until the owner shares it. README explains what it does and how to use it.
- Realm: `gno.land/r/<deployer address>/commitments` on onyx-1 once `./scripts/deploy-testnet.sh` has been run with a faucet-funded key. Local module path used by the tests is `gno.land/r/uplift/commitments`.
- Demo: `./demo/walkthrough.sh`, then the gnoweb page. `demo/walkthrough.webm` records that page. The spoken script is in the README.
- Tests: `gno test ./realms/commitments`

## still needed from the owner

The onyx faucet uses a captcha, so this environment cannot fund a fresh key. The owner creates `uplift-testnet`, requests ugnot at https://faucet.gno.land for network onyx-1, and runs `./scripts/deploy-testnet.sh`. Then they call `Init` with a treasury address and a verifier address. The script prints both commands.

Origin keeps a published repo private until the owner shares it. The hackathon needs a public repo, so the owner turns on public access or mirrors the repo to a public host.
