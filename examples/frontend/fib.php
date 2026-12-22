<?php
function fib($n) {
    if ($n < 2) {
        return $n;
    }
    return fib($n - 1) + fib($n - 2);
}

$total = 0;
for ($i = 0; $i < 10; $i++) {
    $total += $i;
}
$j = 0;
while ($j < 3) {
    $j++;
}
echo fib(15) . "\n";
echo $total . "\n";
echo $j . "\n";
echo "halo php\n";
