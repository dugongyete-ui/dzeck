-- Contoh frontend Lua subset DZECK.
local function fib(n)
  if n < 2 then
    return n
  end
  return fib(n - 1) + fib(n - 2)
end

local total = 0
for i = 1, 9 do
  total = total + i
end
print(fib(15))
print(total)
print("halo" .. " lua")
if total ~= 45 and not (total == 0) then
  print(0)
else
  print(1)
end
