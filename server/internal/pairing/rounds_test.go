package pairing

import "testing"

func TestRoundOutbox(t *testing.T) {
	s, err := OpenService(":memory:")
	if err != nil {
		t.Fatal(err)
	}
	defer s.Close()
	r := Round{Nonce: "abababababababababababababababab", Role: "invitee", Game: "pipes", Day: "2026-12-19", Mode: "race", Outcome: "win", Millis: 1372}
	if !r.Valid() {
		t.Fatal("rejected valid round")
	}
	for i := 0; i < 2; i++ {
		rows, err := s.Rounds("home", "inviter", 0, &r)
		if err != nil || len(rows) != 1 || rows[0].Role != "inviter" {
			t.Fatalf("idempotent authenticated save %v %v", rows, err)
		}
	}
	if rows, err := s.Rounds("another", "inviter", 0, nil); err != nil || len(rows) != 0 {
		t.Fatal("crossed homes")
	}
	r.Mode = "solo"
	if r.Valid() {
		t.Fatal("invalid solo win")
	}
}
