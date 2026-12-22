#!/bin/sh
# Tes Batch 4 Support All: frontend subset Go/Rust/Java/PHP/Ruby
# (di atas Python/JS/C lama), jembatan runtime diperluas
# (stdlib/jembatan.dzeck: Perl, argumen + JSON Python/JS), dan
# katalog kompatibilitas yang jujur.
#
# Bukti frontend: contoh diterjemahkan tools/frontend.dzeck
# (dibangun rantai DZECK dari bibit bootstrap/), hasil DZECK-nya
# dikompilasi rantai yang sama, dijalankan, keluaran persis.
# Konstruksi di luar subset harus ditolak exit non-nol.
# Jembatan runtime butuh python3, node, perl di PATH.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

LULUS=0
TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then
        LULUS=$((LULUS + 1))
        echo "LULUS: $1"
    else
        echo "GAGAL: $1"
    fi
}

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"

bangun() {
    sh scripts/rantai-dzeck.sh "$1" "$2" >"$TMP/bangun.log" 2>&1
}

bangun tools/frontend.dzeck "$TMP/frontend"
catat "tools/frontend.dzeck terbangun rantai DZECK dari bibit" $?

uji_frontend() {
    # $1 bahasa, $2 masukan, $3 nama, $4 berkas diharapkan
    if "$TMP/frontend" "$1" "$2" "$TMP/frontend_$3.dzeck" \
            >"$TMP/frontend.log" 2>&1 \
        && bangun "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3" \
        && "$TMP/frontend_$3" >"$TMP/frontend_$3.out" \
        && cmp -s "$4" "$TMP/frontend_$3.out"; then
        return 0
    fi
    cat "$TMP/frontend.log" "$TMP/bangun.log" 2>/dev/null
    cat "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3.out" 2>/dev/null
    return 1
}

# --- Contoh resmi delapan bahasa -------------------------------------
printf '610\n45\n' >"$TMP/py.diharapkan"
uji_frontend python examples/frontend/fib.py py "$TMP/py.diharapkan"
catat "frontend python fib.py -> DZECK -> jalan: 610/45" $?
printf '42\n0\n1\n2\n' >"$TMP/js.diharapkan"
uji_frontend js examples/frontend/halo.js js "$TMP/js.diharapkan"
catat "frontend js halo.js -> DZECK -> jalan: 42/0/1/2" $?
printf '81\n' >"$TMP/c.diharapkan"
uji_frontend c examples/frontend/halo.c c "$TMP/c.diharapkan"
catat "frontend c halo.c -> DZECK -> jalan: 81" $?
printf '610\n45\n45\nhalo go\n' >"$TMP/go.diharapkan"
uji_frontend go examples/frontend/fib.go go "$TMP/go.diharapkan"
catat "frontend go fib.go (func/var/:=/for/fmt) -> jalan" $?
printf '610\n45\nj = 3\nhalo rust\n' >"$TMP/rust.diharapkan"
uji_frontend rust examples/frontend/fib.rs rust "$TMP/rust.diharapkan"
catat "frontend rust fib.rs (fn/let/for in/println!) -> jalan" $?
printf '610\n45\n3\nhalo java\n' >"$TMP/java.diharapkan"
uji_frontend java examples/frontend/Fib.java java "$TMP/java.diharapkan"
catat "frontend java Fib.java (class/static/main) -> jalan" $?
printf '610\n45\n3\nhalo php\n' >"$TMP/php.diharapkan"
uji_frontend php examples/frontend/fib.php php "$TMP/php.diharapkan"
catat "frontend php fib.php (function/\$var/echo) -> jalan" $?
printf '610\n45\n3\nhalo ruby\n' >"$TMP/ruby.diharapkan"
uji_frontend ruby examples/frontend/fib.rb ruby "$TMP/ruby.diharapkan"
catat "frontend ruby fib.rb (def/end/for.../puts) -> jalan" $?

# --- Probe positif per bahasa baru -----------------------------------
cat >"$TMP/probe.go" <<'EOF'
package main
import "fmt"
func main() {
	var x int = 7
	var s string = "go"
	if x > 10 {
		fmt.Println(1)
	} else if x > 5 {
		fmt.Println(s)
	} else {
		fmt.Println(0)
	}
	for {
		break
	}
	fmt.Printf("%d\n", x)
}
EOF
printf 'go\n7\n' >"$TMP/probe_go.diharapkan"
uji_frontend go "$TMP/probe.go" probe_go "$TMP/probe_go.diharapkan"
catat "frontend go else-if/var string/for tanpa batas/Printf" $?

cat >"$TMP/probe.rs" <<'EOF'
fn sapa(nama: String) -> String {
    return "halo " + nama;
}
fn main() {
    let mut i: i64 = 0;
    loop {
        i += 1;
        if i >= 3 {
            break;
        }
    }
    println!("{}", sapa("rust"));
    println!("{}", i);
}
EOF
printf 'halo rust\n3\n' >"$TMP/probe_rust.diharapkan"
uji_frontend rust "$TMP/probe.rs" probe_rust "$TMP/probe_rust.diharapkan"
catat "frontend rust parameter String/loop/break" $?

cat >"$TMP/Probe.java" <<'EOF'
public class Probe {
    static String sapa(String nama) {
        return "halo " + nama;
    }
    public static void main(String[] args) {
        System.out.println(sapa("java"));
        double d = 1.5;
        boolean b = true;
        if (b) {
            System.out.printf("%f\n", d);
        }
    }
}
EOF
printf 'halo java\n1.5\n' >"$TMP/probe_java.diharapkan"
uji_frontend java "$TMP/Probe.java" probe_java "$TMP/probe_java.diharapkan"
catat "frontend java String/double/boolean/printf" $?

cat >"$TMP/probe.php" <<'EOF'
<?php
function kali(int $a, int $b): int {
    return $a * $b;
}
$s = "php";
$s .= "!";
echo kali(6, 7) . "\n";
echo $s . "\n";
EOF
printf '42\nphp!\n' >"$TMP/probe_php.diharapkan"
uji_frontend php "$TMP/probe.php" probe_php "$TMP/probe_php.diharapkan"
catat "frontend php tipe parameter/kembali + gabung string .= " $?

cat >"$TMP/probe.rb" <<'EOF'
def sapa(nama)
  return "halo " + nama
end
i = 0
while i < 5
  i += 1
  if i == 3
    next
  end
  puts i
end
puts sapa("ruby")
EOF
printf '1\n2\n4\n5\nhalo ruby\n' >"$TMP/probe_ruby.diharapkan"
uji_frontend ruby "$TMP/probe.rb" probe_ruby "$TMP/probe_ruby.diharapkan"
catat "frontend ruby parameter String disimpulkan + next" $?

# --- Di luar subset ditolak (exit non-nol) ---------------------------
tolak() {
    # $1 bahasa, $2 berkas
    if "$TMP/frontend" "$1" "$2" "$TMP/tolak.dzeck" \
            >"$TMP/tolak.log" 2>&1; then
        return 1
    fi
    grep -q "belum didukung\|tidak valid\|wajib\|tidak dikenal" \
        "$TMP/tolak.log"
}
printf 'package main\ntype Titik struct { x int }\nfunc main() {}\n' \
    >"$TMP/buruk.go"
tolak go "$TMP/buruk.go"
catat "frontend go menolak struct (pesan Indonesia)" $?
printf 'struct Titik { x: i64 }\nfn main() {}\n' >"$TMP/buruk.rs"
tolak rust "$TMP/buruk.rs"
catat "frontend rust menolak struct" $?
printf 'public class B {\n    int field = 1;\n    public static void main(String[] args) {}\n}\n' \
    >"$TMP/Buruk.java"
tolak java "$TMP/Buruk.java"
catat "frontend java menolak field" $?
printf '<?php\nclass Titik { public $x; }\n' >"$TMP/buruk.php"
tolak php "$TMP/buruk.php"
catat "frontend php menolak class" $?
printf 'x = 1\nputs "x=#{x}"\n' >"$TMP/buruk.rb"
tolak ruby "$TMP/buruk.rb"
catat "frontend ruby menolak interpolasi string" $?
printf 'import os\nprint(1)\n' >"$TMP/buruk.py"
tolak python "$TMP/buruk.py"
catat "frontend python tetap menolak import" $?

# --- Jembatan runtime diperluas --------------------------------------
if bangun examples/jembatan_runtime2.dzeck "$TMP/jembatan2" \
        && "$TMP/jembatan2" >"$TMP/jembatan2.out" 2>&1; then
    cat "$TMP/jembatan2.out"
    grep -qx 'perl: 42' "$TMP/jembatan2.out" \
        && grep -qx 'perl arg: HALO DZECK' "$TMP/jembatan2.out" \
        && grep -qx 'perl json: \[1,2,3\]' "$TMP/jembatan2.out"
    catat "jembatan perl_eval/perl_eval_arg/perl_eval_json jalan" $?
    grep -qx 'python arg: 42' "$TMP/jembatan2.out" \
        && grep -qx 'python json umur: 17' "$TMP/jembatan2.out" \
        && grep -qx 'js arg: 42' "$TMP/jembatan2.out" \
        && grep -qx 'js json: \[1,4,9\]' "$TMP/jembatan2.out"
    catat "jembatan python/js argumen + hasil JSON jalan" $?
    grep -qx 'runtime_eval perl: 9' "$TMP/jembatan2.out" \
        && grep -qx 'runtime_eval tak dikenal kosong: true' \
            "$TMP/jembatan2.out" \
        && grep -q 'perl=true' "$TMP/jembatan2.out"
    catat "jembatan runtime_eval dispatch + runtime_daftar" $?
else
    cat "$TMP/bangun.log" "$TMP/jembatan2.out" 2>/dev/null
    catat "jembatan perl_eval/perl_eval_arg/perl_eval_json jalan" 1
    catat "jembatan python/js argumen + hasil JSON jalan" 1
    catat "jembatan runtime_eval dispatch + runtime_daftar" 1
fi

# --- Katalog jujur -----------------------------------------------------
grep -q 'terbukti subset' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'bukan.*280 bahasa jalan\|tidak.*280.*jalan' \
        docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'FFI C' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'belum' docs/KATALOG_KOMPATIBILITAS.md
catat "katalog kompatibilitas berstatus jujur per bahasa/kategori" $?

echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
