# QuickJS-NG, as Go source

`qjs.go` is a JavaScript interpreter, [QuickJS-NG](https://github.com/quickjs-ng/quickjs),
as one Go file that a tool made. It is what runs a file plugin's text
([docs/spec/file-plugins.md](../../../../../../../docs/spec/file-plugins.md)).
**It is never edited**: it is made again, and a step of the CI makes it
again and fails when what it made is not what is kept here.

## What is here

| File | What it is |
|---|---|
| `qjs-wasi-reactor.wasm` | QuickJS-NG 0.18.0's own build for WebAssembly, as its project published it with that release, unchanged. Its SHA-256 is `8afa5d73287af5573613e15d5e633e91d8e096b40676f424f104087bc1416678`. It exports the interpreter's C functions and is called into. |
| `qjs.go` | That module turned into Go source by [wasm2go](https://github.com/ncruces/wasm2go) 0.5.0. It imports Go's standard library and nothing else, and no `unsafe`. |
| `make.go` | Makes `qjs.go` from the module. |
| `LICENSE-QuickJS-NG`, `LICENSE-wasm2go` | The licences the two are under, both MIT. |

## Why it is kept, and not made at each build

The server depends on Go's standard library and `golang.org/x/crypto`.
This file is the one piece of somebody else's code beyond them, and it is
here as source so that no module is added for it: a build fetches
nothing more, and what is run can be read. The tool that made it is a
tool of the making, in no `go.mod`.

What it costs is said where it is paid: the file is 8 MB, and compiling
it takes Go some 8 seconds and 2.3 GB of memory on each system it is
built for.

## How it is made

```bash
cd apps/server/core/internal/adapters/box/qjs
go generate        # or: go run make.go
```

`make.go` does three things, and fails at the first that does not hold:

1. It holds the module to the SHA-256 above: what is turned into Go is
   what QuickJS-NG published.
2. It runs the tool at its version, by `go run` with the version in the
   address, so that Go fetches it and holds it to Go's own record of what
   that version is. The tool is run with `-interrupt`: the made code looks,
   at every loop and every call, whether it was told to end, which is how
   a file is stopped where it stands.
3. It sets the most the interpreter's memory may grow to. The module names
   none, so the tool writes WebAssembly's own, 4 GiB; the making sets it to
   1024 pages of 64 KiB, which is 64 MiB. That is one line of `qjs.go`,
   and the only one that is not the tool's.

The tool gives the same file each time, and the same on another system:
that is what lets the CI compare. A tool built from its source's folder,
and not fetched at its version, names itself `(devel)` in the file's
first line: such a file is not the one kept here.

## A newer QuickJS-NG, or a newer tool

Replace the module by the new release's `qjs-wasi-reactor.wasm`, or name
the tool's new version, in `make.go`; make the file again; run the
server's tests. The module asks the system it runs on for 21 functions,
each written by hand as a refusal in `../refusals.go`: a release that
asks for another does not build until it is answered there, and
`TestEveryAskOfASystemIsARefusal` names the count.

## What the module carries

The release's module was built by QuickJS-NG's project with the WASI
SDK, so it holds the C library of that SDK, wasi-libc, as every program
built so does. [THIRD-PARTY-NOTICES.md](../../../../../../../THIRD-PARTY-NOTICES.md)
names it.
