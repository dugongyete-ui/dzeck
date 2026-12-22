# DZECK — English documentation (summary)

> This is a concise English summary. The normative
> documentation is in Indonesian: if this page and the
> Indonesian text disagree, the Indonesian text wins.
> Start with the [main README](../../README.md),
> [getting-started guide](../MULAI.md) (Indonesian), and
> the frozen [language specification](../SPESIFIKASI.md)
> (Indonesian). Term translations are in
> [GLOSSARY.md](GLOSSARY.md).

**ONE LANGUAGE. EVERY PLATFORM. EVERY POSSIBILITY.**

DZECK is a universal, multi-paradigm programming language
whose compiler, standard library, and tools are written in
DZECK itself. The original Rust bootstrap compiler was
deleted after self-hosting parity was proven in CI; the
only non-DZECK artifact left is one seed binary set in
`bootstrap/` (built by the DZECK chain itself, hashes
recorded, rebuilds byte-identical), needed to start the
self-hosting chain. Around the pure core sits a universal
compatibility layer: C FFI, runtime bridges
(Python/JavaScript/Perl/shell proven; Java/.NET unproven),
and source frontends for subsets of other languages.

- Compiler: **dzeckc** · CLI: **dzeck** · Source files:
  **.dzeck** · License: MIT
- Website: <https://dugongyete-ui.github.io/dzeck/>
- Package registry: <https://dzeck-registry-iqw13u.hostkb.com>
- Playground: <https://dzeck-playground-z0lq45.hostkb.com>

## Honest status

The fully proven target is **Linux x86-64 (glibc)**: the
chain compiler → DZECK assembler → DZECK ELF linker builds
executables with no `cc` and no Rust. Windows/macOS/ARM64
executables can be written directly by DZECK tools and are
verified by header/import structure plus mocked execution
on Linux, but have **not** yet run on real Windows/macOS/
ARM hardware — except Termux on a real Android phone,
where `pkg install dzeck` 2.2.0 and `dzeck-halo` printing
`fib(20) = 6765` were verified on the maintainer's device.
Frontends, targets, and bridges are tested subsets, not
complete implementations of the languages in the
compatibility catalog. Remaining work is listed honestly
in [docs/FASE_100.md](../FASE_100.md).

## Install (Linux x86-64)

From an extracted release/repo directory:

```sh
sh install.sh
```

This installs to `~/.local/dzeck` (no sudo, no Rust, no
cc) and adds `~/.local/dzeck/bin` to your PATH. Verify:

```sh
dzeckc ~/.local/dzeck/examples/hello.dzeck -o /tmp/hello && /tmp/hello
```

On Windows use WSL2 (Ubuntu). Details and other channels:
[docs/MULAI.md](../MULAI.md) (Indonesian).

## Hello, DZECK

```dzeck
fn main() {
    let name: String = "DZECK";
    println("Hello from " + name);
    for i in 0..3 {
        println(i);
    }
}
```

Language highlights (Edition 1, frozen in
[docs/SPESIFIKASI.md](../SPESIFIKASI.md), conformance suite
`scripts/spesifikasi-test.sh`):

- `let` / `let mut`, `const`, `if` as an expression,
  `while` / `loop` / `for` over ranges (`0..3`, `0..=3`),
  recursion, closures capturing their environment.
- `struct` + `impl` methods, `enum` + exhaustive `match`
  (a non-exhaustive match is rejected, E0217).
- `Vec<T>`, `Map<K, V>`, `Option<T>`, `String` methods.
- Ownership: heap values move on assignment/argument/
  return; use after move is rejected (E0501). `&T` /
  `&mut T` references; `&mut` borrows are exclusive
  (E0502).
- Integer overflow wraps at the type's width (defined
  behavior). Error messages are in Indonesian, with stable
  codes for the frozen diagnostics (E0201–E0217, E0501,
  E0502).
- Beyond Edition 1's frozen core, the 2.2.0 compiler also
  has traits, generics, macros, attributes, operator
  overloading, async, modules, and C FFI — documented in
  [docs/GRAMMAR.md](../GRAMMAR.md) (Indonesian), not yet
  frozen as edition contract.

## Web and ecosystem

DZECK includes a backend (structured HTTP/JSON, HTTPS,
static files, upload, sessions, WebSocket, SQLite), a
file-routing SSR framework with middleware and hot reload
that deploys as one binary, a package manager with an
online registry, formatter, LSP, and debugger — all
written in DZECK. Examples live in `examples/`, templates
in `templates/`.

## Contributing and security

- Contributions: [CONTRIBUTING.md](../../CONTRIBUTING.md)
  (Indonesian; English issues are welcome). Project
  language is Indonesian, including error messages.
- Code of conduct:
  [CODE_OF_CONDUCT.md](../../CODE_OF_CONDUCT.md).
- Security reports: **do not** open a public issue for an
  unpatched vulnerability — follow
  [SECURITY.md](../../SECURITY.md) (private reporting via
  GitHub Security Advisories).
