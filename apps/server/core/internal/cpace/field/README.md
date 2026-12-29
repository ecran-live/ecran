# Arithmetic modulo 2^255 − 19, copied from Go

`fe.go` and `fe_generic.go` are the Go standard library's own
(`crypto/internal/fips140/edwards25519/field`), which a program cannot
import: Go keeps the package to itself. They are here as they are
there but for their imports, which name the public packages that hold
the same functions (`crypto/subtle`, `encoding/binary`). `mul.go` is
the server's own. `LICENSE` is Go's, under which the two files are
used.

They are here because the pairing's proof needs one function Go does
not offer, a map onto the curve (`../map.go`), and that map has to
take the same time whatever it is given. This is the arithmetic Go
itself signs and verifies with; it takes the same time for every
value.

**`TestTheCopyIsGosOwn` holds the two files equal to the ones of the Go
that builds the server.** When a newer Go changes them the test fails,
and the files are copied anew:

```bash
from="$(go env GOROOT)/src/crypto/internal/fips140/edwards25519/field"
for file in fe.go fe_generic.go; do
  sed -e '/"crypto\/internal\/fips140\/check"/d' \
      -e 's|"crypto/internal/fips140/subtle"|"crypto/subtle"|' \
      -e 's|"crypto/internal/fips140deps/byteorder"|"encoding/binary"|' \
      -e 's|byteorder\.LEUint64(|binary.LittleEndian.Uint64(|g' \
      -e 's|byteorder\.LEPutUint64(|binary.LittleEndian.PutUint64(|g' \
      "$from/$file" > "$file"
done
```
