function fib(n: number): number {
    if (n < 2) {
        return n;
    }
    return fib(n - 1) + fib(n - 2);
}

let total: number = 0;
for (let i: number = 0; i < 10; i++) {
    total += i;
}
let j: number = 0;
while (j < 3) {
    j++;
}
console.log(fib(15));
console.log(total);
console.log(j);
console.log("halo typescript");
