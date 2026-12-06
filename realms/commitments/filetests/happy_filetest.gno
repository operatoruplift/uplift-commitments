// PKGPATH: gno.land/r/uplift/happy_filetest

package happy_filetest

import (
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/uplift/commitments"
)

func main(cur realm) {
	admin := testutils.TestAddress("admin")
	treasury := testutils.TestAddress("treasury")
	verifier := testutils.TestAddress("verifier")
	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")

	ctx := testing.GetContext()
	ctx.Time = time.Unix(1_800_000_000, 0)
	testing.SetContext(ctx)

	testing.SetRealm(testing.NewUserRealm(admin))
	commitments.Init(cross(cur), treasury, verifier)

	deadline := int64(1_800_000_100)
	testing.SetRealm(testing.NewUserRealm(admin))
	commitments.OpenPool(cross(cur), "morning-run", deadline, 2)

	testing.SetRealm(testing.NewUserRealm(alice))
	commitments.Mint(cross(cur), 100_000_000)
	commitments.Approve(cross(cur), commitments.EscrowAddress(), 50_000_000)
	commitments.CreateCommitment(cross(cur), "morning-run", 50_000_000, deadline)

	testing.SetRealm(testing.NewUserRealm(bob))
	commitments.Mint(cross(cur), 100_000_000)
	commitments.Approve(cross(cur), commitments.EscrowAddress(), 50_000_000)
	commitments.CreateCommitment(cross(cur), "morning-run", 50_000_000, deadline)

	testing.SetRealm(testing.NewUserRealm(verifier))
	commitments.RecordProof(cross(cur), "morning-run", alice, 0, "hash-a0", true)
	commitments.RecordProof(cross(cur), "morning-run", alice, 1, "hash-a1", true)
	commitments.RecordProof(cross(cur), "morning-run", bob, 0, "hash-b0", true)
	commitments.RecordProof(cross(cur), "morning-run", bob, 1, "hash-b1", false)

	ctx = testing.GetContext()
	ctx.Time = time.Unix(deadline, 0)
	testing.SetContext(ctx)

	testing.SetRealm(testing.NewUserRealm(alice))
	commitments.Settle(cross(cur), "morning-run")
	commitments.Claim(cross(cur), "morning-run")

	testing.SetRealm(testing.NewUserRealm(bob))
	commitments.Claim(cross(cur), "morning-run")

	testing.SetRealm(testing.NewUserRealm(admin))
	commitments.ClaimTreasury(cross(cur), "morning-run")

	println("alice", commitments.BalanceOf(alice))
	println("bob", commitments.BalanceOf(bob))
	println("treasury", commitments.BalanceOf(treasury))
	println("escrow", commitments.BalanceOf(commitments.EscrowAddress()))
	println("finisher", commitments.IsFinisher("morning-run", alice))
	println("settled", commitments.Settled("morning-run"))
	println("pass", commitments.VerdictHash("morning-run", alice, 1))
	println("miss", commitments.VerdictHash("morning-run", bob, 1))
}

// Output:
// alice 148000000
// bob 50000000
// treasury 2000000
// escrow 0
// finisher true
// settled true
// pass hash-a1
// miss hash-b1
