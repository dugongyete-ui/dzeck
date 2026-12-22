func fib(_ n: Int) -> Int {
    if n < 2 {
        return n
    }
    return fib(n - 1) + fib(n - 2)
}

var total = 0
for i in 0..<10 {
    total += i
}
var j = 0
while j < 3 {
    j += 1
}
print(fib(15))
print(total)
print(j)
print("halo swift")
