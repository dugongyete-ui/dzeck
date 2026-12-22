fn fib(n: i64) -> i64 {
    if n < 2 {
        return n;
    }
    return fib(n - 1) + fib(n - 2);
}

fn main() {
    let mut total: i64 = 0;
    for i in 0..10 {
        total += i;
    }
    let mut j: i64 = 0;
    while j < 3 {
        j += 1;
    }
    println!("{}", fib(15));
    println!("{}", total);
    println!("j = {}", j);
    println!("halo rust");
}
