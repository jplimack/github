// Package main is a module whose every go-ci stage fails; it proves a failing stage fails the run.
package main

import "fmt"

// Add is wrong on purpose.
func Add(a, b int) int {
	return a - b
}

func main() {
	fmt.Println(Add(1, 2))
}
