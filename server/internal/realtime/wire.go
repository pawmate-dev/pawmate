// Package realtime carries replaceable snapshots separately from ordered
// game events. It deliberately has no dependency on the database or HTTP.
package realtime

import (
	"context"
	"encoding/binary"
	"io"
	"math"
	"time"

	"github.com/quic-go/quic-go"
)

const (
	ALPN            = "pawmate/1"
	Name            = "island.pawmate.invalid"
	Pose       byte = 1
	Input      byte = 2
	MaxPayload      = 900
)

func Config() *quic.Config {
	return &quic.Config{EnableDatagrams: true, MaxIncomingStreams: 1, MaxIncomingUniStreams: -1,
		HandshakeIdleTimeout: 2 * time.Second, MaxIdleTimeout: 5 * time.Second, KeepAlivePeriod: time.Second}
}

// Sequence spaces are independent: a new input must not discard a pose.
type Sequence [3]uint32

func (s *Sequence) Accept(b []byte) bool {
	if len(b) < 6 || len(b) > MaxPayload+5 || (b[0] != Pose && b[0] != Input) {
		return false
	}
	if b[0] == Pose {
		if len(b) != 17 {
			return false
		}
		for i, limit := range []float32{1024, 1024, 3.15} {
			v := math.Float32frombits(binary.LittleEndian.Uint32(b[5+4*i:]))
			if !(v > -limit && v < limit) {
				return false
			}
		}
	}
	n := binary.LittleEndian.Uint32(b[1:])
	if int32(n-s[b[0]]) <= 0 {
		return false
	}
	s[b[0]] = n
	return true
}

func Frame(kind byte, seq uint32, payload []byte) []byte {
	b := make([]byte, len(payload)+5)
	b[0] = kind
	binary.LittleEndian.PutUint32(b[1:], seq)
	copy(b[5:], payload)
	return b
}

// A separate writer prevents a lost reliable packet or a slow receiver
// blocking datagrams. Saturated reliable queues fail the session explicitly.
type Link struct {
	Conn    *quic.Conn
	Stream  *quic.Stream
	Events  chan []byte
	Packets chan []byte
}

func New(c *quic.Conn, s *quic.Stream) *Link {
	return &Link{c, s, make(chan []byte, 32), make(chan []byte, 8)}
}
func (l *Link) Send(packet []byte, reliable bool) bool {
	if reliable {
		select {
		case l.Events <- packet:
			return true
		default:
			return false
		}
	}
	select {
	case l.Packets <- packet:
	default:
		select {
		case <-l.Packets:
		default:
		}
		select {
		case l.Packets <- packet:
		default:
		}
	}
	return true
}
func (l *Link) Close() { l.Conn.CloseWithError(0, "") }
func (l *Link) pump(ctx context.Context, ch chan []byte, reliable bool) {
	defer l.Close()
	for {
		select {
		case <-ctx.Done():
			return
		case b := <-ch:
			if reliable {
				header := binary.BigEndian.AppendUint16(nil, uint16(len(b)))
				if _, err := l.Stream.Write(append(header, b...)); err != nil {
					return
				}
			} else if l.Conn.SendDatagram(b) != nil {
				return
			}
		}
	}
}
func (l *Link) Run(receive func([]byte, bool) bool) {
	ctx := l.Conn.Context()
	defer l.Close()
	go l.pump(ctx, l.Packets, false)
	go l.pump(ctx, l.Events, true)
	go func() {
		defer l.Close()
		for {
			var size uint16
			if binary.Read(l.Stream, binary.BigEndian, &size) != nil || size == 0 || size > MaxPayload {
				return
			}
			data := make([]byte, size)
			if _, err := io.ReadFull(l.Stream, data); err != nil || !receive(data, true) {
				return
			}
		}
	}()
	var seq Sequence
	for {
		data, err := l.Conn.ReceiveDatagram(ctx)
		if err != nil {
			return
		}
		if seq.Accept(data) && !receive(data, false) {
			return
		}
	}
}
