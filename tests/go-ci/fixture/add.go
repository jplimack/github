// Package main is a tiny module that the go-ci workflow is tested against.
package main

import "fmt"

// Add returns the sum of a and b.
func Add(a, b int) int {
	return a + b
}

func main() {
	fmt.Println(Add(1, 2))
}
