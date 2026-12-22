#!/bin/sh
# Tes Support All lanjutan 3: frontend subset C# (total 14
# bahasa bersama batch sebelumnya + Lua) dan katalog
# kompatibilitas yang jujur.
#
# Bukti frontend: contoh diterjemahkan tools/frontend.dzeck
# (dibangun rantai DZECK dari bibit bootstrap/), hasil
# DZECK-nya dikompilasi rantai yang sama, dijalankan,
# keluaran persis. Konstruksi di luar subset harus
# ditolak exit non-nol dengan pesan Indonesia + nomor
# baris. Tidak ada dotnet di VM pengembangan: yang
# terbukti adalah terjemahan subset -> DZECK jalan, bukan
# kompilasi C# oleh .NET.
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

# --- Contoh resmi C# --------------------------------------------------
printf '610\n45\n3\nhalo csharp\n' >"$TMP/csharp.diharapkan"
uji_frontend csharp examples/frontend/fib.cs csharp \
    "$TMP/csharp.diharapkan"
catat "frontend csharp fib.cs (namespace/class static/for/while/Console) -> jalan" $?
uji_frontend cs examples/frontend/fib.cs cs_alias \
    "$TMP/csharp.diharapkan"
catat "frontend alias cs = csharp" $?

# --- Probe positif: file-scoped namespace, var/const, char -----------
cat >"$TMP/probe.cs" <<'EOF'
using System;
#nullable enable
namespace Probe;
public static class Program
{
    static string Sapa(string nama)
    {
        return "halo " + nama;
    }

    static int Main()
    {
        const int batas = 3;
        var d = 1.5;
        bool b = true;
        char c = 'A';
        int total = 0;
        for (var i = 0; i <= batas; i++)
        {
            total += i;
        }
        if (b && total == 6)
        {
            Console.WriteLine(Sapa("csharp"));
        }
        else if (total > 6)
        {
            Console.WriteLine(0);
        }
        else
        {
            Console.WriteLine(1);
        }
        Console.Write("total=");
        Console.WriteLine(total);
        Console.WriteLine(d);
        Console.WriteLine(c);
        return 0;
    }
}
EOF
printf 'halo csharp\ntotal=6\n1.5\n65\n' \
    >"$TMP/probe_csharp.diharapkan"
uji_frontend csharp "$TMP/probe.cs" probe_csharp \
    "$TMP/probe_csharp.diharapkan"
catat "frontend csharp namespace;/var/const/char/else-if/int Main" $?

# --- Di luar subset ditolak (exit non-nol, Indonesia + baris) --------
tolak() {
    if "$TMP/frontend" csharp "$1" "$TMP/tolak.dzeck" \
            >"$TMP/tolak.log" 2>&1; then
        return 1
    fi
    grep -q "baris [0-9]" "$TMP/tolak.log" \
        && grep -q "belum didukung\|tidak valid\|wajib" \
            "$TMP/tolak.log"
}
printf 'using System;\nConsole.WriteLine(1);\n' >"$TMP/buruk1.cs"
tolak "$TMP/buruk1.cs"
catat "frontend csharp menolak top-level statements" $?
cat >"$TMP/buruk2.cs" <<'EOF'
class P
{
    static void Main()
    {
        int x = 1;
        Console.WriteLine($"x={x}");
    }
}
EOF
tolak "$TMP/buruk2.cs"
catat "frontend csharp menolak interpolasi string" $?
cat >"$TMP/buruk3.cs" <<'EOF'
class P
{
    static void Main()
    {
        foreach (var x in y)
        {
            Console.WriteLine(x);
        }
    }
}
EOF
tolak "$TMP/buruk3.cs"
catat "frontend csharp menolak foreach" $?
printf 'class P : Q { static void Main() {} }\n' >"$TMP/buruk4.cs"
tolak "$TMP/buruk4.cs"
catat "frontend csharp menolak pewarisan class" $?
printf 'class P { int x = 1; static void Main() {} }\n' \
    >"$TMP/buruk5.cs"
tolak "$TMP/buruk5.cs"
catat "frontend csharp menolak field" $?
cat >"$TMP/buruk6.cs" <<'EOF'
class P
{
    static void Main()
    {
        double d = 1.5m;
        Console.WriteLine(d);
    }
}
EOF
tolak "$TMP/buruk6.cs"
catat "frontend csharp menolak literal decimal" $?
printf 'class P { static async Task Main() {} }\n' \
    >"$TMP/buruk7.cs"
tolak "$TMP/buruk7.cs"
catat "frontend csharp menolak async" $?
cat >"$TMP/buruk8.cs" <<'EOF'
class P
{
    static void Main()
    {
        Console.WriteLine("{0}", 1);
    }
}
EOF
tolak "$TMP/buruk8.cs"
catat "frontend csharp menolak Console format {0} dua argumen" $?

# --- Katalog jujur -----------------------------------------------------
grep -q 'terbukti subset (14 bahasa)' \
        docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'fib.cs' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'fib.lua' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'bukan.*280 bahasa jalan\|tidak.*280.*jalan' \
        docs/KATALOG_KOMPATIBILITAS.md
catat "katalog kompatibilitas 14 frontend subset, status jujur" $?

echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
