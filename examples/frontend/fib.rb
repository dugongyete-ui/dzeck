def fib(n)
  if n < 2
    return n
  end
  return fib(n - 1) + fib(n - 2)
end

total = 0
for i in 0...10
  total += i
end
j = 0
while j < 3
  j += 1
end
puts fib(15)
puts total
puts j
puts "halo ruby"
