package httpapi

import (
	"bytes"
	"context"
	"encoding/binary"
	"encoding/json"
	"io"
	"log/slog"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"pawmate/server/internal/config"
	"pawmate/server/internal/pairing"
)

// Exercise the real client over loopback without touching an installed home.
func TestGodotClient(t *testing.T) {
	if os.Getenv("PAWMATE_TEST_GODOT") != "1" {
		t.Skip("run tools/client integration")
	}
	for _, kind := range []string{"legacy", "catalog"} {
		t.Run(kind, func(t *testing.T) { runGodotSession(t, kind) })
	}
}

func runGodotSession(t *testing.T, kind string) {
	service, err := pairing.OpenService(":memory:")
	if err != nil {
		t.Fatal(err)
	}
	defer service.Close()
	project, err := filepath.Abs("../../../client")
	if err != nil {
		t.Fatal(err)
	}
	worldPath := filepath.Join(t.TempDir(), "pot.glb")
	if err := os.WriteFile(worldPath, minimalWorldGLB(t), 0o600); err != nil {
		t.Fatal(err)
	}
	if kind == "catalog" {
		worldPath = filepath.Join(project, "..", "build", "clay")
	}
	cfg := config.Config{WorldPath: worldPath}
	logger := slog.New(slog.NewTextHandler(io.Discard, nil))
	relay, err := ListenRealtime("127.0.0.1:0", service)
	if err != nil {
		t.Fatal(err)
	}
	defer relay.Close()
	server := httptest.NewServer(RouterWithRelay(cfg, logger, service, relay))
	defer server.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 45*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "godot", "--headless", "--path", project, "--script", "tests/integration.gd", "--", server.URL)
	cmd.Env = append(os.Environ(), "XDG_DATA_HOME="+t.TempDir(), "XDG_CONFIG_HOME="+t.TempDir())
	out, err := cmd.CombinedOutput()
	for _, line := range strings.Split(string(out), "\n") {
		if strings.HasPrefix(line, "QUIC loopback verified in ") {
			t.Log(line)
		}
	}
	if err != nil || strings.Contains(string(out), "ERROR:") || !strings.Contains(string(out), "Integration passed") {
		t.Fatalf("Godot integration: %v\n%s", err, out)
	}
}

// minimalWorldGLB builds a tiny valid GLB 2.0 room fixture so integration
// tests do not depend on the locally generated Blender home.glb asset.
func minimalWorldGLB(t *testing.T) []byte {
	t.Helper()
	positions := []float32{
		-2, 0, -2,
		2, 0, -2,
		2, 0, 2,
		-2, 0, 2,
	}
	var bin bytes.Buffer
	for _, value := range positions {
		if err := binary.Write(&bin, binary.LittleEndian, value); err != nil {
			t.Fatal(err)
		}
	}
	indices := []uint16{0, 1, 2, 0, 2, 3}
	for _, value := range indices {
		if err := binary.Write(&bin, binary.LittleEndian, value); err != nil {
			t.Fatal(err)
		}
	}
	jsonDocument := map[string]any{
		"asset": map[string]any{"version": "2.0"},
		"scene": 0,
		"scenes": []any{
			map[string]any{"nodes": []int{0, 1, 2}},
		},
		"nodes": []any{
			map[string]any{"name": "Foundation", "mesh": 0},
			map[string]any{"name": "Inviter", "translation": []float32{-0.8, 0, -0.3}},
			map[string]any{"name": "Invitee", "translation": []float32{0.8, 0, -0.3}},
		},
		"meshes": []any{
			map[string]any{"primitives": []any{
				map[string]any{
					"attributes": map[string]any{"POSITION": 0},
					"indices":    1,
					"mode":       4,
				},
			}},
		},
		"accessors": []any{
			map[string]any{
				"bufferView": 0, "componentType": 5126, "count": 4, "type": "VEC3",
				"min": []float32{-2, 0, -2}, "max": []float32{2, 0, 2},
			},
			map[string]any{
				"bufferView": 1, "componentType": 5123, "count": 6, "type": "SCALAR",
			},
		},
		"bufferViews": []any{
			map[string]any{"buffer": 0, "byteOffset": 0, "byteLength": 48, "target": 34962},
			map[string]any{"buffer": 0, "byteOffset": 48, "byteLength": 12, "target": 34963},
		},
		"buffers": []any{map[string]any{"byteLength": bin.Len()}},
	}
	jsonBytes, err := json.Marshal(jsonDocument)
	if err != nil {
		t.Fatal(err)
	}
	for len(jsonBytes)%4 != 0 {
		jsonBytes = append(jsonBytes, ' ')
	}
	binaryBytes := bin.Bytes()
	paddedBinary := len(binaryBytes)
	if paddedBinary%4 != 0 {
		paddedBinary += 4 - paddedBinary%4
	}
	total := 12 + 8 + len(jsonBytes) + 8 + paddedBinary
	var glb bytes.Buffer
	writeU32 := func(value uint32) {
		if err := binary.Write(&glb, binary.LittleEndian, value); err != nil {
			t.Fatal(err)
		}
	}
	writeU32(0x46546c67)
	writeU32(2)
	writeU32(uint32(total))
	writeU32(uint32(len(jsonBytes)))
	writeU32(0x4e4f534a)
	glb.Write(jsonBytes)
	writeU32(uint32(paddedBinary))
	writeU32(0x004e4942)
	glb.Write(binaryBytes)
	for glb.Len() < total {
		glb.WriteByte(0)
	}
	return glb.Bytes()
}
