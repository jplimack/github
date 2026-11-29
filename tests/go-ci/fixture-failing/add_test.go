package main

import "testing"

func TestAdd(t *testing.T) {
	t.Parallel()
	if got := Add(2, 3); got != 5 {
		t.Fatalf("Add(2, 3) = %d, want 5", got)
	}
}

func FuzzAdd(f *testing.F) {
	f.Add(2, 3)
	f.Fuzz(func(t *testing.T, a, b int) {
		if Add(a, b) != a+b {
			t.Fatalf("Add(%d, %d) is not the sum", a, b)
		}
	})
}
