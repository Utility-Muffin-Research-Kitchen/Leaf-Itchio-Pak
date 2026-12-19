package leaf

import (
	"path/filepath"
	"testing"
)

func TestLoadEnvironmentSupportedBoards(t *testing.T) {
	for _, platform := range []string{"mlp1", "rgdsplus"} {
		t.Run(platform, func(t *testing.T) {
			primary := t.TempDir()
			secondary := filepath.Join(t.TempDir(), "sd2")
			vars := map[string]string{
				"PLATFORM":                   platform,
				"SDCARD_PATH":                primary,
				"UMRK_SECONDARY_SDCARD_PATH": secondary,
			}
			env, err := loadEnvironment(func(k string) (string, bool) {
				v, ok := vars[k]
				return v, ok
			})
			if err != nil {
				t.Fatalf("loadEnvironment(%s) failed: %v", platform, err)
			}
			if env.Platform != platform {
				t.Errorf("Platform = %q, want %q", env.Platform, platform)
			}
			wantSystem := filepath.Join(primary, ".system", "leaf", "platforms", platform)
			if env.SystemPath != wantSystem {
				t.Errorf("SystemPath = %q, want %q", env.SystemPath, wantSystem)
			}
			wantUserdata := filepath.Join(primary, ".userdata", platform)
			if env.UserdataPath != wantUserdata {
				t.Errorf("UserdataPath = %q, want %q", env.UserdataPath, wantUserdata)
			}
		})
	}
}

func TestLoadEnvironmentRejectsUnknownPlatform(t *testing.T) {
	_, err := loadEnvironment(func(k string) (string, bool) {
		if k == "PLATFORM" {
			return "unknown-board", true
		}
		return "", false
	})
	if err == nil {
		t.Fatal("expected error for unsupported platform")
	}
}
