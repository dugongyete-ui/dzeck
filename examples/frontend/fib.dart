int fib(int n) {
    if (n < 2) {
        return n;
    }
    return fib(n - 1) + fib(n - 2);
}

void main() {
    var total = 0;
    for (var i = 0; i < 10; i++) {
        total += i;
    }
    var j = 0;
    while (j < 3) {
        j++;
    }
    print(fib(15));
    print(total);
    print(j);
    print('halo dart');
}
