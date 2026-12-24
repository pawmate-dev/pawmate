package httpapi

import (
	"net/http"

	"github.com/gin-gonic/gin"

	"pawmate/server/internal/pairing"
)

// Only the authenticated device session determines which calendar is accessible.
func periodsHandler(service *pairing.Service) gin.HandlerFunc {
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
		c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 2048)
		var request struct {
			Revision int64                 `json:"revision"`
			Change   *pairing.PeriodChange `json:"change"`
		}
		if c.ShouldBindJSON(&request) != nil || request.Revision < 0 || (request.Change != nil && !request.Change.Valid()) {
			c.Status(http.StatusBadRequest)
			return
		}
		result, err := service.SyncPeriods(session.PairID, request.Revision, request.Change)
		if err != nil {
			c.Status(http.StatusInternalServerError)
			return
		}
		c.JSON(http.StatusOK, result)
	}
}
