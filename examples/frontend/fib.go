package main

import "fmt"

func fib(n int) int {
	if n < 2 {
		return n
	}
	return fib(n-1) + fib(n-2)
}

func tambah(a, b int) int {
	return a + b
}

func main() {
	total := 0
	for i := 0; i < 10; i++ {
		total += i
	}
	j := 0
	for j < 3 {
		j++
	}
	fmt.Println(fib(15))
	fmt.Println(total)
	fmt.Println(tambah(20, 22) + j)
	fmt.Println("halo go")
}
