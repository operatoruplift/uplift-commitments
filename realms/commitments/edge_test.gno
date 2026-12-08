// SPDX-License-Identifier: MIT

package commitments

import (
	"strings"
	"testing"

	"gno.land/p/nt/markdown/sanitize/v0"
	"gno.land/p/nt/urequire/v0"
)

func TestPreviewMatchesSettle(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("preview-alice")
	bob := user("preview-bob")
	carol := user("preview-carol")
	goal := "preview-match"
	deadline := baseTime + 600

	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 2)
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 20_000_000)
	Approve(cross(cur), EscrowAddress(), 20_000_000)
	CreateCommitment(cross(cur), goal, 20_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(carol))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), goal, 10_000_000, deadline)

	// No passes yet, so a settlement now uses the nobody-finished rule.
	if !PreviewNobodyFinished(goal) || PreviewClaimable(goal, alice) != 9_600_000 || PreviewFinisherCount(goal) != 0 {
		t.Fatalf("early preview alice %d finishers %d nobody %v", PreviewClaimable(goal, alice), PreviewFinisherCount(goal), PreviewNobodyFinished(goal))
	}
	if Standing(goal, alice) != "in progress" || Standing(goal, user("stranger")) != "not joined" {
		t.Fatal(Standing(goal, alice))
	}

	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "pa0", true)
	RecordProof(cross(cur), goal, alice, 1, "pa1", true)
	RecordProof(cross(cur), goal, bob, 0, "pb0", true)
	RecordProof(cross(cur), goal, bob, 1, "pb1", false)
	// carol records nothing: an open day is not a pass

	if Standing(goal, alice) != "finisher" || Standing(goal, bob) != "short" || Standing(goal, carol) != "in progress" {
		t.Fatalf("standings %s %s %s", Standing(goal, alice), Standing(goal, bob), Standing(goal, carol))
	}
	// missed = 30, reward pool = 28.8, alice deposit 10 of 10 finisher deposits
	if PreviewClaimable(goal, alice) != 38_800_000 || PreviewClaimable(goal, bob) != 0 || PreviewClaimable(goal, carol) != 0 {
		t.Fatalf("preview %d %d %d", PreviewClaimable(goal, alice), PreviewClaimable(goal, bob), PreviewClaimable(goal, carol))
	}
	if PreviewTreasury(goal) != 1_200_000 || PreviewFinisherCount(goal) != 1 || PreviewMissedTotal(goal) != 30_000_000 || PreviewNobodyFinished(goal) {
		t.Fatalf("treasury %d missed %d", PreviewTreasury(goal), PreviewMissedTotal(goal))
	}

	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(carol))
	Settle(cross(cur), goal)
	if PreviewClaimable(goal, alice) != ClaimableOf(goal, alice) || PreviewTreasury(goal) != TreasuryAccrued(goal) {
		t.Fatal("preview drifted from settlement")
	}
	if Standing(goal, bob) != "missed" || Standing(goal, carol) != "missed" || Standing(goal, alice) != "finisher" {
		t.Fatal("settled standings")
	}
	testing.SetRealm(testing.NewUserRealm(alice))
	Claim(cross(cur), goal)
	if BalanceOf(alice) != 38_800_000 {
		t.Fatalf("alice %d", BalanceOf(alice))
	}
}

func TestEmptyPoolAndPartialDay(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	empty := "empty-pool"
	partial := "partial-day"
	deadline := baseTime + 40
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), empty, deadline, 1)
	OpenPool(cross(cur), partial, deadline, 2)

	alice := user("partial-alice")
	bob := user("partial-bob")
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), partial, 10_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 10_000_000)
	Approve(cross(cur), EscrowAddress(), 10_000_000)
	CreateCommitment(cross(cur), partial, 10_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), partial, alice, 0, "only-one", true)
	RecordProof(cross(cur), partial, bob, 0, "bob-0", true)
	RecordProof(cross(cur), partial, bob, 1, "bob-1", true)

	if IsFinisher(partial, alice) || !IsFinisher(partial, bob) {
		t.Fatal("one open day is not a finish")
	}
	if PreviewClaimable(partial, bob) != 19_600_000 || PreviewClaimable(partial, alice) != 0 || PreviewTreasury(partial) != 400_000 {
		t.Fatalf("partial preview bob %d alice %d treasury %d", PreviewClaimable(partial, bob), PreviewClaimable(partial, alice), PreviewTreasury(partial))
	}

	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	Settle(cross(cur), empty)
	if NobodyFinished(empty) || TreasuryAccrued(empty) != 0 || FinisherCount(empty) != 0 || MissedTotal(empty) != 0 {
		t.Fatal("empty settlement")
	}
	page := Render("pool/" + empty)
	if !contains(page, "Nobody joined") && !contains(page, "nothing to claim") {
		t.Fatal(page)
	}
	Settle(cross(cur), partial)
	if ClaimableOf(partial, bob) != 19_600_000 || ClaimableOf(partial, alice) != 0 {
		t.Fatal("partial claims")
	}
	openPage := Render("pool/" + partial)
	if !contains(openPage, "pass pass") || !contains(openPage, "pass open") {
		t.Fatal(openPage)
	}
}

func TestTwoPoolsStaySeparate(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("two-alice")
	goalA := "pool-a"
	goalB := "pool-b"
	deadline := baseTime + 30
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goalA, deadline, 1)
	OpenPool(cross(cur), goalB, deadline, 1)
	escrowBefore := BalanceOf(EscrowAddress())
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 12_000_000)
	Approve(cross(cur), EscrowAddress(), 12_000_000)
	CreateCommitment(cross(cur), goalA, 5_000_000, deadline)
	CreateCommitment(cross(cur), goalB, 7_000_000, deadline)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goalA, alice, 0, "a", true)
	RecordProof(cross(cur), goalB, alice, 0, "b", true)
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(alice))
	Settle(cross(cur), goalA)
	Claim(cross(cur), goalA)
	if Settled(goalB) || BalanceOf(alice) != 5_000_000 {
		t.Fatalf("alice %d settledB %v", BalanceOf(alice), Settled(goalB))
	}
	if BalanceOf(EscrowAddress())-escrowBefore != 7_000_000 {
		t.Fatalf("pool B deposit left the escrow, delta %d", BalanceOf(EscrowAddress())-escrowBefore)
	}
	if PreviewClaimable(goalB, alice) != 7_000_000 {
		t.Fatalf("pool B preview %d", PreviewClaimable(goalB, alice))
	}
}

func TestBoundsAndHostileVerdict(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	longGoal := repeatChar('a', maxGoalLen)
	tooLong := repeatChar('b', maxGoalLen+1)
	deadline := baseTime + 80
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), longGoal, deadline, MaxProofDays)
	expectAbort(t, cur, "invalid goal", func() {
		OpenPool(cross(cur), tooLong, deadline, 1)
	})
	expectAbort(t, cur, "invalid goal", func() {
		OpenPool(cross(cur), "bad/id", deadline, 1)
	})
	expectAbort(t, cur, "invalid goal", func() {
		OpenPool(cross(cur), "bad id", deadline, 1)
	})

	alice := user("bound-alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), 3)
	Approve(cross(cur), EscrowAddress(), 3)
	expectAbort(t, cur, "amount too large", func() {
		CreateCommitment(cross(cur), longGoal, maxPoolTotal+1, deadline)
	})
	expectAbort(t, cur, "zero amount", func() {
		CreateCommitment(cross(cur), longGoal, -1, deadline)
	})
	CreateCommitment(cross(cur), longGoal, 3, deadline)

	hostile := "a|b # injected [x](javascript:alert(1)) `tick`"
	exact := repeatChar('h', maxVerdictLen)
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), longGoal, alice, 0, hostile, false)
	RecordProof(cross(cur), longGoal, alice, 1, exact, true)
	expectAbort(t, cur, "invalid verdict", func() {
		RecordProof(cross(cur), longGoal, alice, 2, repeatChar('z', maxVerdictLen+1), true)
	})
	expectAbort(t, cur, "invalid verdict", func() {
		RecordProof(cross(cur), longGoal, alice, 2, "line\nbreak", true)
	})
	expectAbort(t, cur, "day out of range", func() {
		RecordProof(cross(cur), longGoal, alice, -1, "neg", true)
	})
	expectAbort(t, cur, "duplicate proof", func() {
		RecordProof(cross(cur), longGoal, alice, 1, "flip-to-miss", false)
	})
	if ProofsPassed(longGoal, alice) != 1 || VerdictHash(longGoal, alice, 0) != hostile {
		t.Fatal("verdict stored raw")
	}
	page := Render("pool/" + longGoal)
	if !contains(page, sanitize.CodeBlock(hostile)) || !contains(page, exact) {
		t.Fatal(page)
	}
	if contains(page, "\n# injected") {
		t.Fatal("verdict broke out of the code block")
	}

	missing := Render("pool/no-such-pool")
	if !contains(missing, "not found") {
		t.Fatal(missing)
	}
	weird := Render("pool/weird|cell")
	if !contains(weird, "not found") || !contains(weird, sanitize.InlineCode("weird|cell")) {
		t.Fatal(weird)
	}
	unknown := Render("nope")
	if !contains(unknown, "No page") {
		t.Fatal(unknown)
	}
}

func TestTokenEdges(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	alice := user("token-alice")
	bob := user("token-bob")
	short := user("token-short")
	goal := "token-edges"
	deadline := baseTime + 25
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)

	testing.SetRealm(testing.NewUserRealm(alice))
	Mint(cross(cur), MaxMint)
	if BalanceOf(alice) != MaxMint {
		t.Fatalf("max mint balance %d", BalanceOf(alice))
	}
	Approve(cross(cur), EscrowAddress(), maxPoolTotal)
	expectAbort(t, cur, "insufficient balance", func() {
		CreateCommitment(cross(cur), goal, maxPoolTotal, deadline)
	})
	Approve(cross(cur), EscrowAddress(), 5)
	CreateCommitment(cross(cur), goal, 5, deadline)

	testing.SetRealm(testing.NewUserRealm(short))
	Mint(cross(cur), 1)
	Approve(cross(cur), EscrowAddress(), 5)
	expectAbort(t, cur, "insufficient balance", func() {
		CreateCommitment(cross(cur), goal, 5, deadline)
	})

	testing.SetRealm(testing.NewUserRealm(bob))
	Mint(cross(cur), 9)
	Transfer(cross(cur), alice, 4)
	if BalanceOf(bob) != 5 {
		t.Fatalf("bob %d", BalanceOf(bob))
	}
	Approve(cross(cur), alice, 2)
	testing.SetRealm(testing.NewUserRealm(alice))
	TransferFrom(cross(cur), bob, alice, 2)
	if BalanceOf(bob) != 3 {
		t.Fatalf("bob after pull %d", BalanceOf(bob))
	}
	testing.SetRealm(testing.NewUserRealm(bob))
	expectAbort(t, cur, "insufficient allowance", func() {
		TransferFrom(cross(cur), alice, bob, 1)
	})

	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(bob))
	expectAbort(t, cur, "pool closed", func() {
		Mint(cross(cur), 1)
		Approve(cross(cur), EscrowAddress(), 1)
		CreateCommitment(cross(cur), goal, 1, deadline)
	})
	testing.SetRealm(testing.NewUserRealm(user("stranger-claim")))
	expectAbort(t, cur, "not settled", func() {
		Claim(cross(cur), goal)
	})
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, alice, 0, "edge-pass", true)
	testing.SetRealm(testing.NewUserRealm(bob))
	Settle(cross(cur), goal)
	expectAbort(t, cur, "unknown commitment", func() {
		Claim(cross(cur), goal)
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	Claim(cross(cur), goal)
	if !HasClaimed(goal, alice) {
		t.Fatal("claimed")
	}

	urequire.PanicsWithMessage(t, cur, "bad muldiv", func() { mulDiv(-1, 1, 1) })
	urequire.PanicsWithMessage(t, cur, "bad muldiv", func() { mulDiv(1, 1, 0) })
	urequire.PanicsWithMessage(t, cur, "index out of range", func() { _ = PoolAt(-1) })
	urequire.PanicsWithMessage(t, cur, "index out of range", func() { _ = ParticipantAt(goal, -1) })
	urequire.PanicsWithMessage(t, cur, "pool not open", func() { _ = PoolDeadline("missing-pool") })
}

func TestThreeWayDust(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	goal := "three-dust"
	deadline := baseTime + 15
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	var people []address
	for i := 0; i < 3; i++ {
		who := user("dust3-" + itoa(i))
		people = append(people, who)
		testing.SetRealm(testing.NewUserRealm(who))
		Mint(cross(cur), 1)
		Approve(cross(cur), EscrowAddress(), 1)
		CreateCommitment(cross(cur), goal, 1, deadline)
	}
	testing.SetRealm(testing.NewUserRealm(verifierAddr()))
	RecordProof(cross(cur), goal, people[0], 0, "p0", true)
	RecordProof(cross(cur), goal, people[1], 0, "p1", true)
	RecordProof(cross(cur), goal, people[2], 0, "p2", true)
	// a fourth person misses 10 so the 96 percent does not divide by 3
	misser := user("dust3-miss")
	testing.SetRealm(testing.NewUserRealm(misser))
	Mint(cross(cur), 10)
	Approve(cross(cur), EscrowAddress(), 10)
	CreateCommitment(cross(cur), goal, 10, deadline)
	if PreviewTreasury(goal) != 1 {
		t.Fatalf("dust treasury %d", PreviewTreasury(goal))
	}
	var previewSum int64
	for _, who := range people {
		previewSum += PreviewClaimable(goal, who)
	}
	if previewSum+PreviewTreasury(goal) != 13 || PreviewClaimable(goal, misser) != 0 {
		t.Fatalf("sum %d misser %d", previewSum, PreviewClaimable(goal, misser))
	}
	setUnix(deadline)
	testing.SetRealm(testing.NewUserRealm(misser))
	Settle(cross(cur), goal)
	if TreasuryAccrued(goal) != PreviewTreasury(goal) {
		t.Fatal("stored dust")
	}
}

func TestRenderStatuses(cur realm, t *testing.T) {
	setUnix(baseTime)
	if !ready {
		testing.SetRealm(testing.NewUserRealm(adminAddr()))
		Init(cross(cur), treasuryAddr(), verifierAddr())
	}
	goal := "status-pool"
	deadline := baseTime + 12
	who := user("status-alice")
	testing.SetRealm(testing.NewUserRealm(adminAddr()))
	OpenPool(cross(cur), goal, deadline, 1)
	testing.SetRealm(testing.NewUserRealm(who))
	Mint(cross(cur), 1)
	Approve(cross(cur), EscrowAddress(), 1)
	CreateCommitment(cross(cur), goal, 1, deadline)
	if !contains(Render("pool/"+goal), "status | open") || !contains(Render("pool/"+goal), "if settled now") {
		t.Fatal(Render("pool/" + goal))
	}
	setUnix(deadline)
	if !contains(Render("pool/"+goal), "ready to settle") {
		t.Fatal(Render("pool/" + goal))
	}
	home := Render("/")
	if !contains(home, goal) || !contains(home, "get rewarded") || !contains(home, formatTime(deadline)) {
		t.Fatal(home)
	}
}

func repeatChar(c byte, n int) string {
	var b strings.Builder
	for i := 0; i < n; i++ {
		b.WriteByte(c)
	}
	return b.String()
}
