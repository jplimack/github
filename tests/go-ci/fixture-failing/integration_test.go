//go:build integration

package main

import "testing"

func TestAddIntegration(t *testing.T) {
	t.Parallel()
	if got := Add(40, 2); got != 42 {
		t.Fatalf("Add(40, 2) = %d, want 42", got)
	}
}
