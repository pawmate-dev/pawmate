package httpapi

import (
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"os"

	"github.com/gin-gonic/gin"
	"pawmate/server/internal/pairing"
)

// Freeze the bytes and their hash together for the lifetime of this router.
type worldAsset struct {
	data   []byte
	digest string
}

func loadWorld(path string, logger *slog.Logger) worldAsset {
	if path == "" {
		return worldAsset{}
	}
	file, err := os.Open(path)
	if err != nil {
		logger.Error("cannot open configured world")
		return worldAsset{}
	}
	defer file.Close()
	const limit = 32 << 20
	data, err := io.ReadAll(io.LimitReader(file, limit+1))
	if err != nil || len(data) > limit || len(data) < 20 || string(data[:4]) != "glTF" || binary.LittleEndian.Uint32(data[4:]) != 2 || int(binary.LittleEndian.Uint32(data[8:])) != len(data) {
		logger.Error("invalid or oversized GLB world")
		return worldAsset{}
	}
	return worldAsset{data, fmt.Sprintf("%x", sha256.Sum256(data))}
}

func (asset worldAsset) serve(service *pairing.Service) gin.HandlerFunc {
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
		if asset.digest == "" {
			c.Status(http.StatusNotFound)
			return
		}
		c.Data(http.StatusOK, "model/gltf-binary", asset.data)
	}
}
