// SPDX-License-Identifier: MIT

package commitments

import (
	"testing"
	"time"

	"gno.land/p/nt/markdown/sanitize/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/urequire/v0"
)

const baseTime int64 = 1_800_000_000

func adminAddr() address    { return testutils.TestAddress("admin") }
func treasuryAddr() address { return testutils.TestAddress("treasury") }
func verifierAddr() address { return testutils.TestAddress("verifier") }

func setUnix(sec int64) {
	ctx := testing.GetContext()
	ctx.Time = time.Unix(sec, 0)
	testing.SetContext(ctx)
}

func user(name string) address { return testutils.TestAddress(name) }

func expectAbort(t *testing.T, rlm realm, substr string, fn func()) {
	t.Helper()
	urequire.AbortsContains(t, rlm, substr, fn)
}

func TestNotReady(cur realm, t *testing.T) {
	if ready {
		t.Fatal("realm should start uninitialized")
	}
	if !contains(Render(""), "not initialized") {
		t.Fatal(Render(""))
	}
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	expectAbort(t, cur, "invalid address", func() {
		Init(cross(cur), address(""), verifierAddr())
	})
	expectAbort(t, cur, "not ready", func() {
		OpenPool(cross(cur), "early", baseTime+10, 1)
	})
}

func TestMulDiv(t *testing.T) {
	if mulDiv(0, 5, 1) != 0 || mulDiv(5, 0, 1) != 0 {
		t.Fatal("zero")
	}
	if mulDiv(10, FinisherShareBps, Bps) != 9 {
		t.Fatal("96 percent of 10")
	}
	if mulDiv(1, FinisherShareBps, Bps) != 0 {
		t.Fatal("dust on 1")
	}
	got := mulDiv(5_000_000_000_000_000_000, 4_000_000_000_000_000_000, 3_000_000_000_000_000_000)
	if got != 6_666_666_666_666_666_666 {
		t.Fatalf("wide muldiv got %d", got)
	}
}

func TestHappyPath(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("happy-alice")
	bob := user("happy-bob")
	carol := user("happy-carol")
	goal := "happy-path"
	deadline := baseTime + 500
	escrowBefore := BalanceOf(EscrowAddress())

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 2)

	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 20_000_000)
	Approve(cross(cur), EscrowAddress(), 20_000_000)
	CreateCommitment(cross(cur), goal, 20_000_000, deadline)

	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)

	testing.SetRealm(testing.NewUserRealm(carol))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)

	if BalanceOf(EscrowAddress())-escrowBefore != 40_000_000 {
		t.Fatalf("escrow hold %d", BalanceOf(EscrowAddress())-escrowBefore)
	}
	if ParticipantCount(goal) != 3 || ParticipantAt(goal, 1) != bob {
		t.Fatal("participants")
	}

	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "alice-day-0", true)
	RecordProof(cross(cur), goal, alice, 1, "alice-day-1", true)
	RecordProof(cross(cur), goal, bob, 0, "bob-day-0", true)
	RecordProof(cross(cur), goal, bob, 1, "bob-day-1", true)
	RecordProof(cross(cur), goal, carol, 0, "carol-day-0", false)
	RecordProof(cross(cur), goal, carol, 1, "carol-day-1", false)

	expectAbort(t, cur, "duplicate proof", func() {
		RecordProof(cross(cur), goal, carol, 1, "carol-rewrite", true)
	})
	if ProofsPassed(goal, carol) != 0 || ProofsRecorded(goal, carol) != 2 {
		t.Fatal("miss stayed a miss")
	}
	if VerdictHash(goal, carol, 1) != "carol-day-1" || !IsProofRecorded(goal, carol, 1) {
		t.Fatal("hash")
	}
	if !IsFinisher(goal, alice) || !IsFinisher(goal, bob) || IsFinisher(goal, carol) {
		t.Fatal("finisher flags")
	}

	testing.SetRealm(testing.NewUserRealm(alice))
	expectAbort(t, cur, "too early", func() {
		Settle(cross(cur), goal)
	})

	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(alice))
	Settle(cross(cur), goal)

	if ClaimableOf(goal, alice) != 26_400_000 {
		t.Fatalf("alice claimable %d", ClaimableOf(goal, alice))
	}
	if ClaimableOf(goal, bob) != 13_200_000 {
		t.Fatalf("bob claimable %d", ClaimableOf(goal, bob))
	}
	if ClaimableOf(goal, carol) != 0 {
		t.Fatalf("carol claimable %d", ClaimableOf(goal, carol))
	}
	if TreasuryAccrued(goal) != 400_000 || NobodyFinished(goal) || FinisherCount(goal) != 2 {
		t.Fatalf("treasury %d finishers %d", TreasuryAccrued(goal), FinisherCount(goal))
	}
	if MissedTotal(goal) != 10_000_000 || !Settled(goal) {
		t.Fatal("settled totals")
	}

	expectAbort(t, cur, "already settled", func() {
		Settle(cross(cur), goal)
	})
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	expectAbort(t, cur, "already settled", func() {
		RecordProof(cross(cur), goal, alice, 0, "late", true)
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	Claim(cross(cur), goal)
	testing.SetRealm(testing.NewUserRealm(bob))
	Claim(cross(cur), goal)
	testing.SetRealm(testing.NewUserRealm(carol))
	Claim(cross(cur), goal)
	treasuryBefore := BalanceOf(treasuryAddr())
	ClaimTreasury(cross(cur), goal)

	if BalanceOf(alice) != 26_400_000 || BalanceOf(bob) != 13_200_000 || BalanceOf(carol) != 0 {
		t.Fatalf("balances alice %d bob %d carol %d", BalanceOf(alice), BalanceOf(bob), BalanceOf(carol))
	}
	if BalanceOf(treasuryAddr())-treasuryBefore != 400_000 {
		t.Fatalf("treasury delta %d", BalanceOf(treasuryAddr())-treasuryBefore)
	}
	if BalanceOf(EscrowAddress()) != escrowBefore {
		t.Fatalf("escrow not cleared, delta %d", BalanceOf(EscrowAddress())-escrowBefore)
	}
	if !HasClaimed(goal, alice) || !TreasuryClaimed(goal) {
		t.Fatal("claimed flags")
	}
	testing.SetRealm(testing.NewUserRealm(alice))
	expectAbort(t, cur, "already claimed", func() {
		Claim(cross(cur), goal)
	})
	expectAbort(t, cur, "treasury already claimed", func() {
		ClaimTreasury(cross(cur), goal)
	})

	page := Render("pool/" + goal)
	if !contains(page, alice.String()) || !contains(page, "26.400000 UPLIFT") || !contains(page, "settled") {
		t.Fatal(page)
	}
	if !contains(page, "miss") || !contains(page, sanitize.CodeBlock("carol-day-1")) {
		t.Fatal(page)
	}
	if !contains(page, "pass") || !contains(page, sanitize.CodeBlock("alice-day-1")) {
		t.Fatal(page)
	}
	if !contains(page, "get rewarded") || !contains(page, "pass pass") {
		t.Fatal(page)
	}
	home := Render("")
	if !contains(home, goal) || !contains(home, "Testnet only") || !contains(home, "scoreboard") {
		t.Fatal(home)
	}
}

func TestEveryoneFinishes(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("all-alice")
	bob := user("all-bob")
	goal := "everyone-finishes"
	deadline := baseTime + 100

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 5_000_000)
	Approve(cross(cur), EscrowAddress(), 5_000_000)
	CreateCommitment(cross(cur), goal, 5_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 7_000_000)
	Approve(cross(cur), EscrowAddress(), 7_000_000)
	CreateCommitment(cross(cur), goal, 7_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "a", true)
	RecordProof(cross(cur), goal, bob, 0, "b", true)
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Settle(cross(cur), goal)
	if TreasuryAccrued(goal) != 0 || NobodyFinished(goal) || FinisherCount(goal) != 2 {
		t.Fatalf("treasury %d", TreasuryAccrued(goal))
	}
	if ClaimableOf(goal, alice) != 5_000_000 || ClaimableOf(goal, bob) != 7_000_000 {
		t.Fatal("refunds")
	}
	testing.SetRealm(testing.NewUserRealm(alice))
	Claim(cross(cur), goal)
	testing.SetRealm(testing.NewUserRealm(bob))
	Claim(cross(cur), goal)
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	ClaimTreasury(cross(cur), goal)
	if BalanceOf(alice) != 5_000_000 || BalanceOf(bob) != 7_000_000 {
		t.Fatal("balances")
	}
}

func TestNobodyFinishes(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("none-alice")
	bob := user("none-bob")
	goal := "nobody-finishes"
	deadline := baseTime + 100

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 2)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "a0", true)
	RecordProof(cross(cur), goal, alice, 1, "a1", false)
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	Settle(cross(cur), goal)
	if !NobodyFinished(goal) || FinisherCount(goal) != 0 {
		t.Fatal("nobody")
	}
	if ClaimableOf(goal, alice) != 9_600_000 || ClaimableOf(goal, bob) != 9_600_000 {
		t.Fatalf("shares %d %d", ClaimableOf(goal, alice), ClaimableOf(goal, bob))
	}
	if TreasuryAccrued(goal) != 800_000 || MissedTotal(goal) != 20_000_000 {
		t.Fatalf("treasury %d missed %d", TreasuryAccrued(goal), MissedTotal(goal))
	}
	treasuryBefore := BalanceOf(treasuryAddr())
	testing.SetRealm(testing.NewUserRealm(alice))
	Claim(cross(cur), goal)
	testing.SetRealm(testing.NewUserRealm(bob))
	Claim(cross(cur), goal)
	ClaimTreasury(cross(cur), goal)
	if BalanceOf(alice) != 9_600_000 || BalanceOf(bob) != 9_600_000 {
		t.Fatal("balances")
	}
	if BalanceOf(treasuryAddr())-treasuryBefore != 800_000 {
		t.Fatal("treasury")
	}
}

func TestDustGoesToTreasury(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("dust-alice")
	bob := user("dust-bob")
	goal := "dust"
	deadline := baseTime + 50

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 1)
	Approve(cross(cur), EscrowAddress(), 1)
	CreateCommitment(cross(cur), goal, 1, deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 1)
	Approve(cross(cur), EscrowAddress(), 1)
	CreateCommitment(cross(cur), goal, 1, deadline)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "pass", true)
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(alice))
	Settle(cross(cur), goal)
	if ClaimableOf(goal, alice) != 1 || ClaimableOf(goal, bob) != 0 || TreasuryAccrued(goal) != 1 {
		t.Fatalf("alice %d bob %d treasury %d", ClaimableOf(goal, alice), ClaimableOf(goal, bob), TreasuryAccrued(goal))
	}
}

func TestProofAfterDeadline(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("late-alice")
	bob := user("late-bob")
	goal := "late-proof"
	deadline := baseTime + 20

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 8_000_000)
	Approve(cross(cur), EscrowAddress(), 8_000_000)
	CreateCommitment(cross(cur), goal, 8_000_000, deadline)
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 8_000_000)
	Approve(cross(cur), EscrowAddress(), 8_000_000)
	expectAbort(t, cur, "pool closed", func() {
		CreateCommitment(cross(cur), goal, 8_000_000, deadline)
	})
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "just-in-time", true)
	testing.SetRealm(testing.NewUserRealm(alice))
	Settle(cross(cur), goal)
	if !IsFinisher(goal, alice) || ClaimableOf(goal, alice) != 8_000_000 || TreasuryAccrued(goal) != 0 {
		t.Fatal("late proof should still count")
	}
}

func TestVerifierRotation(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("rotate-alice")
	next := user("verifier-two")
	goal := "rotate"
	deadline := baseTime + 80

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 3_000_000)
	Approve(cross(cur), EscrowAddress(), 3_000_000)
	CreateCommitment(cross(cur), goal, 3_000_000, deadline)

	expectAbort(t, cur, "not verifier", func() {
		RecordProof(cross(cur), goal, alice, 0, "nope", true)
	})
	expectAbort(t, cur, "not admin", func() {
		SetVerifier(cross(cur), next)
	})

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	SetVerifier(cross(cur), next)
	if Verifier() != next {
		t.Fatal("verifier")
	}
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	expectAbort(t, cur, "not verifier", func() {
		RecordProof(cross(cur), goal, alice, 0, "old", true)
	})
	testing.SetRealm(testing.NewUserRealm(next))
	RecordProof(cross(cur), goal, alice, 0, "new", true)
	if ProofsPassed(goal, alice) != 1 {
		t.Fatal("new verifier")
	}
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	SetVerifier(cross(cur), verifierAddr())
}

func TestPoolFull(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	goal := "full-pool"
	deadline := baseTime + 90
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	for i := 0; i < MaxParticipants; i++ {
		who := user("full-" + itoa(i))
		testing.SetRealm(testing.NewUserRealm(who))
		Mint(cross(cur), 1)
		Approve(cross(cur), EscrowAddress(), 1)
		CreateCommitment(cross(cur), goal, 1, deadline)
	}
	if ParticipantCount(goal) != MaxParticipants {
		t.Fatal("count")
	}
	extra := user("full-extra")
	testing.SetRealm(testing.NewUserRealm(extra))
	Mint(cross(cur), 1)
	Approve(cross(cur), EscrowAddress(), 1)
	expectAbort(t, cur, "pool full", func() {
		CreateCommitment(cross(cur), goal, 1, deadline)
	})
}

func TestRejections(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("reject-alice")
	goal := "rejections"
	deadline := baseTime + 70

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	expectAbort(t, cur, "invalid goal", func() {
		OpenPool(cross(cur), "has space", deadline, 1)
	})
	expectAbort(t, cur, "zero days", func() {
		OpenPool(cross(cur), "days0", deadline, 0)
	})
	expectAbort(t, cur, "too many days", func() {
		OpenPool(cross(cur), "days-many", deadline, MaxProofDays+1)
	})
	expectAbort(t, cur, "deadline in the past", func() {
		OpenPool(cross(cur), "past", baseTime, 1)
	})
	expectAbort(t, cur, "already ready", func() {
		Init(cross(cur), treasuryAddr(), verifierAddr())
	})

	OpenPool(cross(cur), goal, deadline, 1)
	expectAbort(t, cur, "pool exists", func() {
		OpenPool(cross(cur), goal, deadline, 1)
	})
	expectAbort(t, cur, "pool not open", func() {
		CreateCommitment(cross(cur), "missing", 1, deadline)
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 1_000)
	expectAbort(t, cur, "insufficient allowance", func() {
		CreateCommitment(cross(cur), goal, 1_000, deadline)
	})
	Approve(cross(cur), EscrowAddress(), 1_000)
	expectAbort(t, cur, "terms mismatch", func() {
		CreateCommitment(cross(cur), goal, 1_000, deadline+1)
	})
	expectAbort(t, cur, "zero amount", func() {
		CreateCommitment(cross(cur), goal, 0, deadline)
	})
	CreateCommitment(cross(cur), goal, 1_000, deadline)
	expectAbort(t, cur, "already joined", func() {
		Approve(cross(cur), EscrowAddress(), 1)
		CreateCommitment(cross(cur), goal, 1, deadline)
	})

	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	expectAbort(t, cur, "unknown commitment", func() {
		RecordProof(cross(cur), goal, adminAddr(), 0, "hash", true)
	})
	expectAbort(t, cur, "day out of range", func() {
		RecordProof(cross(cur), goal, alice, 1, "hash", true)
	})
	expectAbort(t, cur, "invalid verdict", func() {
		RecordProof(cross(cur), goal, alice, 0, "", true)
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	expectAbort(t, cur, "not settled", func() {
		Claim(cross(cur), goal)
	})
	expectAbort(t, cur, "not settled", func() {
		ClaimTreasury(cross(cur), goal)
	})
	expectAbort(t, cur, "mint amount", func() {
		Mint(cross(cur), 0)
	})
	expectAbort(t, cur, "mint amount", func() {
		Mint(cross(cur), MaxMint+1)
	})
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	expectAbort(t, cur, "invalid address", func() {
		SetVerifier(cross(cur), address(""))
	})

	home := Render("/")
	if !contains(home, goal) {
		t.Fatal(home)
	}
	missing := Render("pool/does-not-exist")
	if !contains(missing, "not found") {
		t.Fatal(missing)
	}
}

func itoa(n int) string {
	if n == 0 {
		return "0"
	}
	var digits [4]byte
	i := len(digits)
	for n > 0 {
		i--
		digits[i] = byte('0' + n%10)
		n /= 10
	}
	return string(digits[i:])
}

func contains(s, sub string) bool {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return true
		}
	}
	return false
}
