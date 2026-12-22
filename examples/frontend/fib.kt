fun fib(n: Int): Int {
    if (n < 2) {
        return n
    }
    return fib(n - 1) + fib(n - 2)
}

fun main() {
    var total = 0
    for (i in 0 until 10) {
        total += i
    }
    var j = 0
    while (j < 3) {
        j++
    }
    println(fib(15))
    println(total)
    println(j)
    println("halo kotlin")
}
