package cpace

import (
	"crypto/hkdf"
	"crypto/sha512"
	json "encoding/json/v2"
	"os"
	"testing"
)

// One whole pairing with nothing left to chance, as the contract's package
// keeps it. An app's own code for the device's side is held to the same
// file, so the two sides are held to each other without meeting.
const pairingFile = "../../../../../packages/contract/vectors/pairing.json"

type sealedVector struct {
	Label  string `json:"label"`
	Key    hexed  `json:"key"`
	Plain  string `json:"plain"`
	Sealed hexed  `json:"sealed"`
}

func TestAWholePairingIsTheContracts(t *testing.T) {
	whole(t, pairingFile, channel, func(code string, _ []byte) ask {
		if len(code) != 8 {
			t.Fatalf("the code %q", code)
		}
		return ask{
			func(sid, scalar []byte) ([]byte, error) { return Ask(code, sid, scalar) },
			func(sid, asked, scalar []byte) ([]byte, *Session, error) { return Answer(code, sid, asked, scalar) },
		}
	})
}

// The same for a first start from an app: the word's hash in the code's
// place, and a channel of its own.
const firstStartFile = "../../../../../packages/contract/vectors/first-start.json"

func TestAWholeFirstStartIsTheContracts(t *testing.T) {
	whole(t, firstStartFile, firstStart, func(_ string, held []byte) ask {
		if len(held) != 32 {
			t.Fatalf("what is held of the word: %x", held)
		}
		return ask{
			func(sid, scalar []byte) ([]byte, error) { return AskFirstStart(held, sid, scalar) },
			func(sid, asked, scalar []byte) ([]byte, *Session, error) {
				return AnswerFirstStart(held, sid, asked, scalar)
			},
		}
	})
}

// A message made for a pairing by a code proves nothing at a first start,
// and the other way round: the channel is part of what both sides start
// from, so the same secret in both gives two sessions that share nothing.
func TestAFirstStartAndAPairingShareNoMessage(t *testing.T) {
	secret, sid, scalar := []byte("48291357"), make([]byte, SessionBytes), make([]byte, ScalarBytes)
	scalar[0] = 8
	paired, err := Ask(string(secret), sid, scalar)
	if err != nil {
		t.Fatal(err)
	}
	first, err := AskFirstStart(secret, sid, scalar)
	if err != nil {
		t.Fatal(err)
	}
	if string(paired) == string(first) {
		t.Fatal("the two channels make one message of one secret")
	}
	if string(channel) == string(firstStart) {
		t.Fatal("the two channels are one")
	}
}

// ask is the two sides of one kind of proof, over what a vector holds.
type ask struct {
	ask    func(sid, scalar []byte) ([]byte, error)
	answer func(sid, asked, scalar []byte) ([]byte, *Session, error)
}

// whole runs a vector from its first message to what is sealed.
func whole(t *testing.T, file string, over []byte, sides func(code string, held []byte) ask) {
	t.Helper()
	data, err := os.ReadFile(file)
	if err != nil {
		t.Fatal(err)
	}
	var v struct {
		Code    string `json:"code"`
		Held    hexed  `json:"held"`
		Channel hexed  `json:"channel"`
		Session hexed  `json:"session"`
		Device  struct {
			Scalar  hexed `json:"scalar"`
			Message hexed `json:"message"`
		} `json:"device"`
		Server struct {
			Scalar  hexed `json:"scalar"`
			Message hexed `json:"message"`
		} `json:"server"`
		Key    hexed `json:"key"`
		Proofs struct {
			Server hexed `json:"server"`
			Device hexed `json:"device"`
		} `json:"proofs"`
		Sealed struct {
			ByTheDevice sealedVector `json:"by_the_device"`
			ByTheServer sealedVector `json:"by_the_server"`
		} `json:"sealed"`
	}
	if err := json.Unmarshal(data, &v, json.RejectUnknownMembers(false)); err != nil {
		t.Fatal(err)
	}
	if len(v.Key) != sha512.Size || len(v.Sealed.ByTheServer.Sealed) == 0 {
		t.Fatalf("the vector was not read whole: %+v", v)
	}
	same(t, "the channel", over, v.Channel)
	side := sides(v.Code, v.Held)

	asked, err := side.ask(v.Session, v.Device.Scalar)
	if err != nil {
		t.Fatal(err)
	}
	same(t, "the device's message", asked, v.Device.Message)
	answer, server, err := side.answer(v.Session, asked, v.Server.Scalar)
	if err != nil {
		t.Fatal(err)
	}
	same(t, "the server's message", answer, v.Server.Message)
	device, err := Hear(v.Session, v.Device.Scalar, asked, answer)
	if err != nil {
		t.Fatal(err)
	}
	same(t, "the session's key, at the server", server.key[:], v.Key)
	same(t, "the session's key, at the device", device.key[:], v.Key)
	same(t, "the server's proof", server.ServerProof(), v.Proofs.Server)
	same(t, "the device's proof", device.DeviceProof(), v.Proofs.Device)

	for _, c := range []struct {
		vector sealedVector
		label  string
		seal   func([]byte) []byte
		open   func([]byte) ([]byte, error)
	}{
		{v.Sealed.ByTheDevice, fromDevice, device.SealByDevice, server.OpenFromDevice},
		{v.Sealed.ByTheServer, fromServer, server.SealByServer, device.OpenFromServer},
	} {
		if c.vector.Label != c.label {
			t.Errorf("the label %q, and the vector's %q", c.label, c.vector.Label)
		}
		key, _ := hkdf.Key(sha512.New, v.Key, v.Session, c.label, 32)
		same(t, "the key of "+c.label, key, c.vector.Key)
		same(t, "sealed, "+c.label, c.seal([]byte(c.vector.Plain)), c.vector.Sealed)
		plain, err := c.open(c.vector.Sealed)
		if err != nil || string(plain) != c.vector.Plain {
			t.Errorf("opened, %s: %q %v", c.label, plain, err)
		}
	}
}
