package httpapi

import (
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
	"pawmate/server/internal/pairing"
)

type roomPoint struct {
	X float64 `json:"x" binding:"gt=0,lt=10"`
	Y float64 `json:"y" binding:"gt=0,lt=8"`
}

// Each instance hosts one couple. Clients publish their initial position
// and subsequent moves. Empty polls only read the partner position.
func roomHandler(service *pairing.Service) gin.HandlerFunc {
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
		if request.Position != nil {
			positions[session.Role] = *request.Position
		}
		point, found := positions[partner]
		mu.Unlock()
		if !found {
			c.JSON(http.StatusOK, gin.H{})
			return
		}
		c.JSON(http.StatusOK, gin.H{"partner": point})
	}
}
