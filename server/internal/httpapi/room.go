package httpapi

import (
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
	"pawmate/server/internal/pairing"
)

type roomPoint struct {
	X float64 `json:"x" binding:"gt=-100,lt=100"`
	Y float64 `json:"y" binding:"gt=-100,lt=100"`
	// Facing is the normalized Y-axis yaw in radians so the partner avatar
	// turns the same way as the remote player. Older clients omit it (0).
	Facing float64 `json:"facing" binding:"gte=-3.15,lte=3.15"`
}

// Each instance hosts one couple. Clients publish their initial position
// and subsequent moves. Empty polls only read the partner position.
func roomHandler(service *pairing.Service, digest string) gin.HandlerFunc {
	var mu sync.Mutex
	positions := make(map[string]roomPoint)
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
			World    string     `json:"world"`
			Position *roomPoint `json:"position"`
		}
		if c.ShouldBindJSON(&request) != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid_position"})
			return
		}
		partner := "inviter"
		if session.Role == "inviter" {
			partner = "invitee"
		}
		mu.Lock()
		if request.Position != nil && request.World == digest {
			positions[session.Role] = *request.Position
		}
		point, found := positions[partner]
		mu.Unlock()
		result := gin.H{}
		if digest != "" {
			result["world"] = digest
		}
		if found && request.World == digest {
			result["partner"] = point
		}
		c.JSON(http.StatusOK, result)
	}
}
