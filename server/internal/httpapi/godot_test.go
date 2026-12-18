package httpapi

import (
	"context"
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
	service, err := pairing.OpenService(":memory:")
	if err != nil {
		t.Fatal(err)
	}
	defer service.Close()
	project, err := filepath.Abs("../../../client")
	if err != nil {
		t.Fatal(err)
	}
	cfg := config.Config{WorldPath: filepath.Join(project, "world/home.glb")}
	logger := slog.New(slog.NewTextHandler(io.Discard, nil))
	server := httptest.NewServer(NewRouter(cfg, logger, service))
	defer server.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 45*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "godot", "--headless", "--path", project, "--script", "tests/integration.gd", "--", server.URL)
	cmd.Env = append(os.Environ(), "XDG_DATA_HOME="+t.TempDir(), "XDG_CONFIG_HOME="+t.TempDir())
	out, err := cmd.CombinedOutput()
	if err != nil || strings.Contains(string(out), "ERROR:") || !strings.Contains(string(out), "Integration passed") {
		t.Fatalf("Godot integration: %v\n%s", err, out)
	}
}
