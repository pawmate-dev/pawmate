package httpapi

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"encoding/binary"
	"encoding/hex"
	"io"
	"math"
	"math/big"
	"net"
	"sync"
	"time"

	"github.com/quic-go/quic-go"
	"pawmate/server/internal/pairing"
	rt "pawmate/server/internal/realtime"
)

// The authenticated room response pins an ephemeral TLS certificate and
// grants a single use ticket. A restart invalidates both. The UDP listener
// never accepts a client-supplied identity, role or long-lived bearer token.
type ticket struct {
	token   string
	expires time.Time
}
type Relay struct {
	listener  *quic.Listener
	cert      []byte
	service   *pairing.Service
	mu        sync.Mutex
	grants    map[string]ticket
	peers     map[*rt.Link]pairing.Session
	sequence  rt.Sequence
	positions map[string]roomPoint
}

func ListenRealtime(address string, service *pairing.Service) (*Relay, error) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		return nil, err
	}
	now := time.Now()
	template := &x509.Certificate{SerialNumber: big.NewInt(1), DNSNames: []string{rt.Name},
		NotBefore: now.Add(-time.Hour), NotAfter: now.AddDate(10, 0, 0), KeyUsage: x509.KeyUsageDigitalSignature,
		ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}}
	cert, err := x509.CreateCertificate(rand.Reader, template, template, &key.PublicKey, key)
	if err != nil {
		return nil, err
	}
	listener, err := quic.ListenAddr(address, &tls.Config{NextProtos: []string{rt.ALPN}, Certificates: []tls.Certificate{{Certificate: [][]byte{cert}, PrivateKey: key}}}, rt.Config())
	if err != nil {
		return nil, err
	}
	r := &Relay{listener: listener, cert: cert, service: service, grants: map[string]ticket{}, peers: map[*rt.Link]pairing.Session{}}
	go func() {
		for {
			c, err := listener.Accept(context.Background())
			if err != nil {
				return
			}
			go r.handle(c)
		}
	}()
	return r, nil
}
func (r *Relay) Close() { r.listener.Close() }
func (r *Relay) offer(token string) map[string]any {
	r.mu.Lock()
	defer r.mu.Unlock()
	now := time.Now()
	for id, t := range r.grants {
		if now.After(t.expires) {
			delete(r.grants, id)
		}
	}
	if len(r.grants) >= 64 {
		return nil
	}
	var id [32]byte
	rand.Read(id[:])
	key := hex.EncodeToString(id[:])
	r.grants[key] = ticket{token, now.Add(10 * time.Second)}
	return map[string]any{"port": r.listener.Addr().(*net.UDPAddr).Port, "ticket": key, "certificate": r.cert}
}
func (r *Relay) handle(c *quic.Conn) {
	defer c.CloseWithError(0, "")
	if !c.ConnectionState().SupportsDatagrams {
		return
	}
	ctx, cancel := context.WithTimeout(c.Context(), 3*time.Second)
	defer cancel()
	s, err := c.AcceptStream(ctx)
	if err != nil {
		return
	}
	s.SetDeadline(time.Now().Add(3 * time.Second))
	var id [32]byte
	if _, err = io.ReadFull(s, id[:]); err != nil {
		return
	}
	key := hex.EncodeToString(id[:])
	r.mu.Lock()
	grant := r.grants[key]
	delete(r.grants, key)
	r.mu.Unlock()
	if time.Now().After(grant.expires) {
		return
	}
	session, err := r.service.Authenticate(grant.token)
	if err != nil || session.Status != "paired" {
		return
	}
	link := rt.New(c, s)
	r.mu.Lock()
	r.peers[link] = session
	r.mu.Unlock()
	defer func() { r.mu.Lock(); delete(r.peers, link); r.mu.Unlock() }()
	if _, err = s.Write([]byte{1}); err != nil {
		return
	}
	s.SetDeadline(time.Time{})
	go r.revalidate(link, grant.token, session)
	link.Run(func(data []byte, reliable bool) bool {
		r.mu.Lock()
		defer r.mu.Unlock()
		r.forward(session, data, reliable)
		return true
	})
}

// Both transports share the same latest snapshot. This lets HTTP-only
// peers see datagram users and prevents fallback to a stale pre-QUIC pose.
// Caller owns r.mu. No network writes block this critical section.
func (r *Relay) forward(session pairing.Session, data []byte, reliable bool) {
	if !reliable && data[0] == rt.Pose {
		if r.positions == nil {
			r.positions = make(map[string]roomPoint)
		}
		value := func(i int) float64 { return float64(math.Float32frombits(binary.LittleEndian.Uint32(data[i:]))) }
		r.positions[session.Role] = roomPoint{X: value(5), Y: value(9), Facing: value(13)}
	}
	if !reliable {
		// Monotonic relay sequence survives a sender reconnect.
		r.sequence[data[0]]++
		binary.LittleEndian.PutUint32(data[1:], r.sequence[data[0]])
	}
	for peer, other := range r.peers {
		if other.PairID == session.PairID && other.Role != session.Role && !peer.Send(data, reliable) {
			go peer.Close()
		}
	}
}

// Revoke an established transport when HTTP device access is withdrawn.
func (r *Relay) revalidate(l *rt.Link, token string, original pairing.Session) {
	ticker := time.NewTicker(3 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case <-l.Conn.Context().Done():
			return
		case <-ticker.C:
			s, err := r.service.Authenticate(token)
			if err != nil || s.Status != "paired" || s.PairID != original.PairID || s.Role != original.Role {
				l.Close()
				return
			}
		}
	}
}
