package realtime

import (
	"encoding/binary"
	"math"
	"testing"
)

func TestSequence(t *testing.T) {
	var seq Sequence
	pose := make([]byte, 12)
	bad := Frame(Pose, 10, pose)
	binary.LittleEndian.PutUint32(bad[5:], math.Float32bits(float32(math.NaN())))
	for _, test := range []struct {
		packet []byte
		accept bool
	}{
		{nil, false}, {Frame(3, 1, pose), false}, {Frame(Input, 2, make([]byte, MaxPayload+1)), false},
		{Frame(Pose, 1, pose), true}, {Frame(Pose, 4, pose), true}, {Frame(Pose, 3, pose), false},
		{Frame(Pose, 4, pose), false}, {Frame(Input, 1, []byte{1}), true}, {bad, false}, {Frame(Pose, 5, pose), true},
	} {
		if seq.Accept(test.packet) != test.accept {
			t.Fatal("unexpected datagram acceptance")
		}
	}
}
