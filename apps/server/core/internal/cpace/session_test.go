package cpace

import (
	"bytes"
	"crypto/rand"
	"testing"
)

func random(n int) []byte {
	b := make([]byte, n)
	rand.Read(b)
	return b
}

// pair runs both sides, the device with one code and the server with what
// was typed.
func pair(t *testing.T, shown, typed string) (device, server *Session) {
	t.Helper()
	sid, a, b := random(SessionBytes), random(ScalarBytes), random(ScalarBytes)
	asked, err := Ask(shown, sid, a)
	if err != nil {
		t.Fatal(err)
	}
	answer, server, err := Answer(typed, sid, asked, b)
	if err != nil {
		t.Fatal(err)
	}
	device, err = Hear(sid, a, asked, answer)
	if err != nil {
		t.Fatal(err)
	}
	return device, server
}

func TestTheSameCodeGivesTheSameSession(t *testing.T) {
	device, server := pair(t, "48291357", "48291357")
	if !SameProof(device.DeviceProof(), server.DeviceProof()) || !SameProof(device.ServerProof(), server.ServerProof()) {
		t.Fatal("the two sides' proofs differ")
	}
	if SameProof(device.DeviceProof(), device.ServerProof()) {
		t.Fatal("the device's proof and the server's are one")
	}
	said := []byte(`{"name":"The television"}`)
	opened, err := server.OpenFromDevice(device.SealByDevice(said))
	if err != nil || !bytes.Equal(opened, said) {
		t.Fatalf("what the device sealed: %q %v", opened, err)
	}
	handed := []byte(`{"credential":"made-up"}`)
	opened, err = device.OpenFromServer(server.SealByServer(handed))
	if err != nil || !bytes.Equal(opened, handed) {
		t.Fatalf("what the server sealed: %q %v", opened, err)
	}
}

// T3: with another code neither proof is the other side's, and nothing
// sealed by one side is opened by the other.
func TestAnotherCodeGivesNothing(t *testing.T) {
	device, server := pair(t, "48291357", "48291358")
	if SameProof(device.DeviceProof(), server.DeviceProof()) || SameProof(device.ServerProof(), server.ServerProof()) {
		t.Fatal("a proof passed with another code")
	}
	if _, err := server.OpenFromDevice(device.SealByDevice([]byte("x"))); err != ErrSealed {
		t.Fatalf("the server opened it: %v", err)
	}
	if _, err := device.OpenFromServer(server.SealByServer([]byte("x"))); err != ErrSealed {
		t.Fatalf("the device opened it: %v", err)
	}
}

// T3: what was said in one pairing proves nothing in another, though the
// code is the same.
func TestAProofIsOfOneSession(t *testing.T) {
	first, _ := pair(t, "48291357", "48291357")
	_, second := pair(t, "48291357", "48291357")
	if SameProof(first.DeviceProof(), second.DeviceProof()) {
		t.Fatal("a proof passed in another session")
	}
	if _, err := second.OpenFromDevice(first.SealByDevice([]byte("x"))); err != ErrSealed {
		t.Fatalf("opened in another session: %v", err)
	}
}

// What one side seals, that side's own direction alone opens: an answer
// cannot be sent back as if the other side had said it.
func TestWhatIsSealedGoesOneWay(t *testing.T) {
	device, server := pair(t, "48291357", "48291357")
	if _, err := device.OpenFromServer(device.SealByDevice([]byte("x"))); err != ErrSealed {
		t.Fatalf("the device's own words taken for the server's: %v", err)
	}
	if _, err := server.OpenFromDevice(server.SealByServer([]byte("x"))); err != ErrSealed {
		t.Fatalf("the server's own words taken for the device's: %v", err)
	}
	sealed := device.SealByDevice([]byte("the device's name"))
	sealed[3] ^= 1
	if _, err := server.OpenFromDevice(sealed); err != ErrSealed {
		t.Fatalf("a changed byte passed: %v", err)
	}
}

func TestWhatIsNotAMessage(t *testing.T) {
	sid, scalar := random(SessionBytes), random(ScalarBytes)
	asked, _ := Ask("48291357", sid, scalar)
	for name, try := range map[string]func() error{
		"a short session": func() error { _, err := Ask("48291357", sid[:15], scalar); return err },
		"a long session":  func() error { _, _, err := Answer("48291357", append(sid, 0), asked, scalar); return err },
		"a short message": func() error { _, _, err := Answer("48291357", sid, asked[:31], scalar); return err },
		"a long message":  func() error { _, _, err := Answer("48291357", sid, append(asked, 0), scalar); return err },
		"a short scalar":  func() error { _, err := Ask("48291357", sid, scalar[:31]); return err },
		"an answer of 31": func() error { _, err := Hear(sid, scalar, asked, asked[:31]); return err },
		"a message of 31": func() error { _, err := Hear(sid, scalar, asked[:31], asked); return err },
		"a session of 15": func() error { _, err := Hear(sid[:15], scalar, asked, asked); return err },
	} {
		if err := try(); err != ErrMessage {
			t.Errorf("%s: %v", name, err)
		}
	}
}
