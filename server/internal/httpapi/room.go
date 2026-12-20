package httpapi

import (
	"encoding/binary"
	"math"
	"net/http"

	"github.com/gin-gonic/gin"
	"pawmate/server/internal/pairing"
	rt "pawmate/server/internal/realtime"
)

type roomPoint struct {
	X float64 `json:"x" binding:"gt=-1024,lt=1024"`
	Y float64 `json:"y" binding:"gt=-1024,lt=1024"`
	// Facing is the normalized Y-axis yaw in radians so the partner avatar
	// turns the same way as the remote player. Older clients omit it (0).
	Facing float64 `json:"facing" binding:"gte=-3.15,lte=3.15"`
}

// Each instance hosts one couple. Clients publish their initial position
// and subsequent moves. Empty polls only read the partner position.
func roomHandler(service *pairing.Service, digest string, relay *Relay) gin.HandlerFunc {
	if relay == nil {
		relay = &Relay{}
	}
	return func(c *gin.Context) {
		c.Header("Cache-Control", "no-store")
		session, err := service.Authenticate(deviceBearerToken(c))
		if err != nil {
			deviceError(c, err)
			return
		}
		if session.Status != "paired" {
			deviceError(c, pairing.ErrNotPaired)
			return
		}
		c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 1024)
		var request struct {
			After    *int64         `json:"round_after"`
			Round    *pairing.Round `json:"round"`
			Revision *int64         `json:"revision"`
			World    string         `json:"world"`
			Realtime bool           `json:"realtime"`
			Position *roomPoint     `json:"position"`
		}
		if c.ShouldBindJSON(&request) != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_position"})
			return
		}
		result := gin.H{}
		if request.After != nil {
			if *request.After < 0 || (request.Round != nil && !request.Round.Valid()) {
				c.Status(http.StatusBadRequest)
				return
			}
			rows, err := service.Rounds(session.PairID, session.Role, *request.After, request.Round)
			if err != nil {
				c.Status(http.StatusInternalServerError)
				return
			}
			if len(rows) > 0 {
				result["rounds"] = rows
			}
		}
		partner := "inviter"
		if session.Role == "inviter" {
			partner = "invitee"
		}
		relay.mu.Lock()
		if request.Position != nil && request.World == digest {
			point := request.Position
			packet := make([]byte, 17)
			packet[0] = rt.Pose
			for i, v := range []float64{point.X, point.Y, point.Facing} {
				binary.LittleEndian.PutUint32(packet[5+i*4:], math.Float32bits(float32(v)))
			}
			relay.forward(session, packet, false)
		}
		point, found := relay.positions[partner]
		relay.mu.Unlock()
		if request.Revision != nil {
			plan, err := service.ReadPlan(session.PairID, *request.Revision)
			if err != nil {
				c.Status(http.StatusInternalServerError)
				return
			}
			if plan != nil {
				result["plan"] = plan
			}
		}
		if digest != "" {
			result["world"] = digest
		}
		if found && request.World == digest {
			result["partner"] = point
		}
		if relay.listener != nil && request.Realtime && request.World == digest {
			result["realtime"] = relay.offer(deviceBearerToken(c))
		}
		c.JSON(http.StatusOK, result)
	}
}

// Updates are explicit and versioned. Stale devices must reconcile before retrying.
func savePlanHandler(service *pairing.Service) gin.HandlerFunc {
	return func(c *gin.Context) {
		c.Header("Cache-Control", "no-store")
		session, err := service.Authenticate(deviceBearerToken(c))
		if err != nil {
			deviceError(c, err)
			return
		}
		if session.Status != "paired" {
			deviceError(c, pairing.ErrNotPaired)
			return
		}
		c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 65536)
		var p pairing.Plan
		if c.ShouldBindJSON(&p) != nil || !p.Valid() {
			c.Status(http.StatusBadRequest)
			return
		}
		ok, err := service.SavePlan(session.PairID, p)
		if err != nil {
			c.Status(http.StatusInternalServerError)
			return
		}
		if !ok {
			c.Status(http.StatusConflict)
			return
		}
		c.JSON(http.StatusOK, gin.H{"revision": p.Revision + 1})
	}
}
