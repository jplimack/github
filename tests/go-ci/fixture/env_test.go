package main

import (
	"os"
	"testing"
)

// TestEnvReachesTests proves the test-env input reaches go test. It does nothing unless asked to.
func TestEnvReachesTests(t *testing.T) {
	t.Parallel()
	if os.Getenv("FIXTURE_CHECK_ENV") == "" {
		t.Skip("FIXTURE_CHECK_ENV is not set")
	}
	if got := os.Getenv("FIXTURE_ENV"); got != "set" {
		t.Fatalf("FIXTURE_ENV = %q, want %q", got, "set")
	}
}
