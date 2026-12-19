//go:build pawmate_native

// Command native builds the Godot extension. Only the game thread crosses
// the ABI. All DNS, handshake, UDP and stream operations run asynchronously.
package main

import "C"
import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"io"
	"net"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/quic-go/quic-go"
	rt "pawmate/server/internal/realtime"
)

type offer struct {
	Host        string
	Port        int
	Certificate []byte
	Ticket      string
}
type client struct {
	cancel context.CancelFunc
	mu     sync.Mutex
	link   *rt.Link
	done   bool
	latest [3][]byte
	events chan []byte
}

var clients = map[string]*client{}
var lock sync.Mutex

func (p *client) run(ctx context.Context, o offer) {
	defer func() { p.mu.Lock(); p.done = true; p.mu.Unlock() }()
	ticket, err := hex.DecodeString(o.Ticket)
	if err != nil || len(ticket) != 32 {
		return
	}
	cert, err := x509.ParseCertificate(o.Certificate)
	if err != nil {
		return
	}
	roots := x509.NewCertPool()
	roots.AddCert(cert)
	cfg := &tls.Config{RootCAs: roots, ServerName: rt.Name, NextProtos: []string{rt.ALPN}}
	dial, cancel := context.WithTimeout(ctx, 3*time.Second)
	defer cancel()
	conn, err := quic.DialAddr(dial, net.JoinHostPort(o.Host, strconv.Itoa(o.Port)), cfg, rt.Config())
	if err != nil {
		return
	}
	defer conn.CloseWithError(0, "")
	stop := context.AfterFunc(ctx, func() { conn.CloseWithError(0, "") })
	defer stop()
	if !conn.ConnectionState().SupportsDatagrams {
		return
	}
	stream, err := conn.OpenStreamSync(dial)
	if err != nil {
		return
	}
	stream.SetDeadline(time.Now().Add(3 * time.Second))
	if _, err = stream.Write(ticket); err != nil {
		return
	}
	var ack [1]byte
	if _, err = io.ReadFull(stream, ack[:]); err != nil || ack[0] != 1 {
		return
	}
	stream.SetDeadline(time.Time{})
	l := rt.New(conn, stream)
	p.mu.Lock()
	p.link = l
	p.mu.Unlock()
	l.Run(func(data []byte, reliable bool) bool {
		if reliable {
			select {
			case p.events <- data:
				return true
			default:
				return false
			}
		}
		p.mu.Lock()
		p.latest[data[0]] = data
		p.mu.Unlock()
		return true
	})
}

// The bridge carries only ASCII. The network uses raw bytes, never JSON
// or Godot object serialization. Each instance owns one cancellable link.
func dispatch(command string) string {
	id, rest, ok := strings.Cut(command, " ")
	if !ok {
		return ""
	}
	op, value, _ := strings.Cut(rest, " ")
	lock.Lock()
	defer lock.Unlock()
	p := clients[id]
	if op == "close" || op == "open" {
		if p != nil {
			p.cancel()
			delete(clients, id)
		}
		if op == "close" {
			return ""
		}
		var o offer
		if json.Unmarshal([]byte(value), &o) != nil {
			return ""
		}
		ctx, cancel := context.WithCancel(context.Background())
		p = &client{cancel: cancel, events: make(chan []byte, 32)}
		clients[id] = p
		go p.run(ctx, o)
		return "ok"
	}
	if p == nil {
		return "down"
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.done {
		return "down"
	}
	if p.link == nil {
		return "waiting"
	}
	if op == "poll" {
		for i, b := range p.latest {
			if b != nil {
				p.latest[i] = nil
				return "d" + base64.StdEncoding.EncodeToString(b)
			}
		}
		select {
		case b := <-p.events:
			return "e" + base64.StdEncoding.EncodeToString(b)
		default:
			return "up"
		}
	}
	b, err := base64.StdEncoding.DecodeString(value)
	if err != nil || len(b) < 1 || len(b) > rt.MaxPayload+5 {
		return ""
	}
	if op == "event" && len(b) <= rt.MaxPayload || op == "send" {
		if p.link.Send(b, op == "event") {
			return "ok"
		}
	}
	return ""
}

//export exchange
func exchange(command *C.char) *C.char { return C.CString(dispatch(C.GoString(command))) }

//export shutdownLinks
func shutdownLinks() {
	lock.Lock()
	defer lock.Unlock()
	for id, p := range clients {
		p.cancel()
		delete(clients, id)
	}
}
func main() {}
