// Contoh frontend C# subset DZECK.
using System;

namespace Contoh
{
    public static class Fib
    {
        static int Hitung(int n)
        {
            if (n < 2)
            {
                return n;
            }
            return Hitung(n - 1) + Hitung(n - 2);
        }

        public static void Main(string[] args)
        {
            int total = 0;
            for (int i = 0; i < 10; i++)
            {
                total += i;
            }
            var j = 0;
            while (j < 3)
            {
                j++;
            }
            Console.WriteLine(Hitung(15));
            Console.WriteLine(total);
            Console.WriteLine(j);
            Console.WriteLine("halo csharp");
        }
    }
}
