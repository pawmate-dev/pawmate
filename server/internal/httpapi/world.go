package httpapi

import (
	"crypto/sha256"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"os"
	"path/filepath"

	"github.com/gin-gonic/gin"
	"pawmate/server/internal/pairing"
)

// Freeze the bytes and their hash together for the lifetime of this router.
type worldAsset struct {
	data   []byte
	digest string
	parts  map[string][]byte
}

func loadWorld(path string, logger *slog.Logger) worldAsset {
	if path == "" {
		return worldAsset{}
	}
	if info, err := os.Stat(path); err == nil && info.IsDir() {
		return loadKit(path, logger)
	}
	return loadModel(path, logger)
}

// File names define stable slots. Build the manifest from actual file contents,
// so editing a GLB and restarting never requires hand-editing hashes.
func loadKit(dir string, logger *slog.Logger) worldAsset {
	index := map[string]string{}
	parts := map[string][]byte{}
	total := 0
	for _, slot := range []string{"bare", "world", "Inviter", "Invitee", "oak", "maple", "pine", "stone", "daisy", "marigold", "aster", "poppy", "pot", "sofa", "bed", "art", "table"} {
		path := filepath.Join(dir, slot+".glb")
		if slot == "world" {
			path = filepath.Join(dir, "world.pwi")
		}
		info, err := os.Lstat(path)
		if os.IsNotExist(err) {
			continue
		}
		if err != nil || !info.Mode().IsRegular() {
			logger.Error("invalid kit file")
			return worldAsset{}
		}
		var model worldAsset
		if slot == "world" {
			if info.Size() != 4+512*99*4 {
				return worldAsset{}
			}
			raw, err := os.ReadFile(path)
			if err != nil || len(raw) != 4+512*99*4 || string(raw[:4]) != "PWI1" {
				return worldAsset{}
			}
			model = worldAsset{data: raw, digest: fmt.Sprintf("%x", sha256.Sum256(raw))}
		} else {
			model = loadModel(path, logger)
		}
		total += len(model.data)
		if model.digest == "" || total > 32<<20 {
			logger.Error("invalid or oversized model kit")
			return worldAsset{}
		}
		index[slot] = model.digest
		parts[model.digest] = model.data
	}
	if len(index) == 0 {
		logger.Error("empty model kit")
		return worldAsset{}
	}
	data, _ := json.Marshal(index)
	return worldAsset{data: data, digest: fmt.Sprintf("%x", sha256.Sum256(data)), parts: parts}
}

func loadModel(path string, logger *slog.Logger) worldAsset {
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
	return worldAsset{data: data, digest: fmt.Sprintf("%x", sha256.Sum256(data))}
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
		if digest := c.Param("digest"); digest != "" {
			part, found := asset.parts[digest]
			if !found {
				c.Status(http.StatusNotFound)
				return
			}
			c.Data(http.StatusOK, "model/gltf-binary", part)
			return
		}
		if asset.parts != nil {
			c.Data(http.StatusOK, "application/json", asset.data)
			return
		}
		c.Data(http.StatusOK, "model/gltf-binary", asset.data)
	}
}
