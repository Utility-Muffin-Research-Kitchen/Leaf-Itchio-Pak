package power

import (
	"os"
	"path/filepath"
	"testing"
)

func TestFindPowerDeviceWithPattern_NoMatch(t *testing.T) {
	_, err := findPowerDeviceWithPattern("/nonexistent/does-not-exist/event*")
	if err == nil {
		t.Error("expected error when no devices match pattern")
	}
}

func TestHasXylemBoardMarker(t *testing.T) {
	dir := t.TempDir()
	missing := filepath.Join(dir, "board")
	if hasXylemBoardMarker(missing) {
		t.Fatal("expected false when no board marker exists")
	}
	if err := os.WriteFile(missing, []byte("XYLEM_BOARD=mlp1\n"), 0o644); err != nil {
		t.Fatalf("write marker: %v", err)
	}
	if !hasXylemBoardMarker(filepath.Join(dir, "other"), missing) {
		t.Fatal("expected true when a board marker file exists")
	}
}
