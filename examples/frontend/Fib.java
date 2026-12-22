public class Fib {
    static int fib(int n) {
        if (n < 2) {
            return n;
        }
        return fib(n - 1) + fib(n - 2);
    }

    public static void main(String[] args) {
        int total = 0;
        for (int i = 0; i < 10; i++) {
            total += i;
        }
        int j = 0;
        while (j < 3) {
            j++;
        }
        System.out.println(fib(15));
        System.out.println(total);
        System.out.println(j);
        System.out.println("halo java");
    }
}
