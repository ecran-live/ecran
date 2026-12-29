package acts_test

import (
	"bytes"
	"encoding/base64"
	json "encoding/json/v2"
	"errors"
	"net/netip"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/cpace"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

const (
	code      = "48291357"
	otherCode = "48291358"
)

type pairingBench struct {
	*bench
	token   string
	keys    *doubles.Keys
	pairing *acts.Pairing
	devices *acts.Devices
}

func withPairing(t *testing.T) *pairingBench {
	t.Helper()
	b, token := owned(t)
	p := &pairingBench{bench: b, token: token, keys: &doubles.Keys{}}
	p.pairing = acts.NewPairing(b.owner, b.records, b.guests, b.records, p.keys, b.clock, system.Random{})
	p.devices = acts.NewDevices(b.owner, b.records, b.guests, b.clock, b.playing)
	return p
}

func (p *pairingBench) typeCode(t *testing.T, typed string) {
	t.Helper()
	if err := p.pairing.Type(p.token, typed, "", home); err != nil {
		t.Fatalf("typing %q: %v", typed, err)
	}
}

// ask is a device asking, and whether the server's proof was the one due.
func (p *pairingBench) ask(t *testing.T, device *doubles.Device) (answered, proved bool) {
	t.Helper()
	answered, message, proof, err := p.pairing.Ask(device.Session, device.Asked, home)
	if err != nil {
		t.Fatalf("asking: %v", err)
	}
	if !answered {
		return false, false
	}
	return true, device.Hear(message, proof)
}

func introduction(name, platform string) []byte {
	said, _ := json.Marshal(contract.Introduction{Name: name, Platform: platform})
	return said
}

// prove is a device sending its proof and its name, and what it was handed.
func (p *pairingBench) prove(device *doubles.Device, name string) (contract.Handover, error) {
	sealed, err := p.pairing.Prove(device.Session, device.Shared.DeviceProof(), device.Shared.SealByDevice(introduction(name, "tvos")))
	if err != nil {
		return contract.Handover{}, err
	}
	handed, err := device.Shared.OpenFromServer(sealed)
	if err != nil {
		return contract.Handover{}, err
	}
	var handover contract.Handover
	return handover, json.Unmarshal(handed, &handover, json.RejectUnknownMembers(true))
}

// paired is a device that went the whole way.
func (p *pairingBench) paired(t *testing.T, shown, name string) contract.Handover {
	t.Helper()
	device := doubles.NewDevice(shown)
	p.typeCode(t, shown)
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatalf("the device that shows %s: answered %v, proved %v", shown, answered, proved)
	}
	handover, err := p.prove(device, name)
	if err != nil {
		t.Fatal(err)
	}
	return handover
}

func TestACodeTypedPairsTheDeviceThatShowsIt(t *testing.T) {
	p := withPairing(t)
	device := doubles.NewDevice(code)
	if answered, _ := p.ask(t, device); answered {
		t.Fatal("a device was answered before any code was typed")
	}
	if state, _ := p.pairing.State(); state != acts.NoCode {
		t.Fatalf("before a code: %v", state)
	}
	p.typeCode(t, "4829 1357")
	if state, _ := p.pairing.State(); state != acts.CodeStands {
		t.Fatalf("a code typed: %v", state)
	}
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatalf("answered %v, the server's proof %v", answered, proved)
	}
	if len(p.records.Devices()) != 0 {
		t.Fatal("a device was kept before it proved itself")
	}
	handover, err := p.prove(device, "  The television ")
	if err != nil {
		t.Fatal(err)
	}
	kept := p.records.Devices()
	if len(kept) != 1 || kept[0].Name != "The television" || kept[0].Platform != "tvos" || !kept[0].Since.Equal(p.clock.Now()) {
		t.Fatalf("the device kept: %+v", kept)
	}
	if strings.Contains(handover.Credential, string(kept[0].Secret[:])) || !strings.HasPrefix(handover.Credential, kept[0].ID+".") {
		t.Fatalf("the credential %q and the record %+v", handover.Credential, kept[0])
	}
	who, err := p.devices.Who(handover.Credential)
	if err != nil || who.ID != kept[0].ID {
		t.Fatalf("the credential handed over: %+v %v", who, err)
	}
	private, has := p.records.ServerKey()
	public, _ := p.keys.Public(private)
	if !has || !bytes.Equal(handover.Server.Key, public) {
		t.Fatal("the key handed over is not the server's")
	}
	if state, paired := p.pairing.State(); state != acts.CodePaired || paired.Name != "The television" {
		t.Fatalf("after the pairing: %v %+v", state, paired)
	}
}

func TestTypingACodeAsksForThePasswordAgain(t *testing.T) {
	p := withPairing(t)
	if err := p.pairing.Type("made-up", code, "", home); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	p.clock.Advance(domain.AskedLife + time.Second)
	if err := p.pairing.Type(p.token, code, "", home); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("the password given long ago: %v", err)
	}
	if state, _ := p.pairing.State(); state != acts.NoCode {
		t.Fatalf("a code stands that was refused: %v", state)
	}
	if err := p.owner.Confirm(p.token, password, home); err != nil {
		t.Fatal(err)
	}
	p.typeCode(t, code)
}

func TestWhatIsNotACode(t *testing.T) {
	p := withPairing(t)
	for _, typed := range []string{"", "4829135", "482913579", "4829135a", "４８２９１３５７", "00000000", "77777777", "12345678", "87654321",
		"4829 1357\n", strings.Repeat("4829 1357 ", 8)} {
		if err := p.pairing.Type(p.token, typed, "", home); !errors.Is(err, domain.ErrNotACode) {
			t.Errorf("%q: %v", typed, err)
		}
	}
	for _, typed := range []string{"48291357", "4829 1357", "4829-1357", " 48 29 13 57 ", "00000001"} {
		if err := p.pairing.Type(p.token, typed, "", home); err != nil {
			t.Errorf("%q: %v", typed, err)
		}
	}
}

// T3: the code is what both sides prove with. With another code typed, the
// device sees that the server does not hold its code, and the server takes
// no proof of the device's.
func TestAnotherCodePairsNothing(t *testing.T) {
	p := withPairing(t)
	device := doubles.NewDevice(code)
	p.typeCode(t, otherCode)
	answered, proved := p.ask(t, device)
	if !answered || proved {
		t.Fatalf("answered %v, and the server's proof passed: %v", answered, proved)
	}
	if _, err := p.prove(device, "A device"); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("the device's proof under another code: %v", err)
	}
	if len(p.records.Devices()) != 0 {
		t.Fatal("a device was kept")
	}
	if _, has := p.records.ServerKey(); has {
		t.Fatal("a key was made for a pairing that was none")
	}
}

// T3: one answer, one proof. A wrong proof ends the pairing, and the right
// one after it is too late: whoever is in between gets one try.
func TestAWrongProofEndsThatPairing(t *testing.T) {
	p := withPairing(t)
	device := doubles.NewDevice(code)
	p.typeCode(t, code)
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatal("the device was not answered")
	}
	wrong := bytes.Clone(device.Shared.DeviceProof())
	wrong[0] ^= 1
	sealed := device.Shared.SealByDevice(introduction("A device", ""))
	if _, err := p.pairing.Prove(device.Session, wrong, sealed); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("a wrong proof: %v", err)
	}
	if _, err := p.pairing.Prove(device.Session, device.Shared.DeviceProof(), sealed); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("the right proof after a wrong one: %v", err)
	}
	if answered, _ := p.ask(t, device); answered {
		t.Fatal("a spent session was answered again")
	}
	if len(p.records.Devices()) != 0 {
		t.Fatal("a device was kept")
	}
}

// T3: the right proof with something sealed in another pairing, or
// changed on the way, makes no device.
func TestWhatIsSealedMustBeThisPairings(t *testing.T) {
	for name, change := range map[string]func(sealed []byte, other *doubles.Device) []byte{
		"a changed byte": func(sealed []byte, _ *doubles.Device) []byte { sealed[2] ^= 1; return sealed },
		"cut short":      func(sealed []byte, _ *doubles.Device) []byte { return sealed[:len(sealed)-1] },
		"nothing":        func([]byte, *doubles.Device) []byte { return nil },
		"sealed in another one": func(_ []byte, other *doubles.Device) []byte {
			return other.Shared.SealByDevice(introduction("Another", ""))
		},
	} {
		p := withPairing(t)
		device, other := doubles.NewDevice(code), doubles.NewDevice(code)
		p.typeCode(t, code)
		p.ask(t, device)
		p.ask(t, other)
		sealed := change(device.Shared.SealByDevice(introduction("A device", "")), other)
		if _, err := p.pairing.Prove(device.Session, device.Shared.DeviceProof(), sealed); !errors.Is(err, domain.ErrNoPairing) {
			t.Errorf("%s: %v", name, err)
		}
		if len(p.records.Devices()) != 0 {
			t.Errorf("%s: a device was kept", name)
		}
	}
}

// T2 and T3: every answer is one guess at the code for whoever asked, so a
// typed code answers a few and then nobody.
func TestATypedCodeAnswersAFew(t *testing.T) {
	p := withPairing(t)
	p.typeCode(t, code)
	var strangers []*doubles.Device
	for range domain.TypedCodeAnswers {
		stranger := doubles.NewDevice(otherCode)
		if answered, proved := p.ask(t, stranger); !answered || proved {
			t.Fatalf("a stranger: answered %v, proved %v", answered, proved)
		}
		strangers = append(strangers, stranger)
	}
	// Asking the same again is told the same again, and is no new answer.
	_, first, proof, _ := p.pairing.Ask(strangers[0].Session, strangers[0].Asked, home)
	_, again, proofAgain, _ := p.pairing.Ask(strangers[0].Session, strangers[0].Asked, home)
	if !bytes.Equal(first, again) || !bytes.Equal(proof, proofAgain) {
		t.Fatal("the same ask was answered anew")
	}
	// The same session with another message is not answered.
	if answered, _, _, _ := p.pairing.Ask(strangers[0].Session, doubles.NewDevice(code).Asked, home); answered {
		t.Fatal("a session was answered a second message")
	}
	device := doubles.NewDevice(code)
	if answered, _ := p.ask(t, device); answered {
		t.Fatalf("a typed code answered more than %d", domain.TypedCodeAnswers)
	}
	// The owner types the code again, and the device is answered.
	p.typeCode(t, code)
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatal("a code typed anew did not answer the device")
	}
}

func TestATypedCodeStandsForAMoment(t *testing.T) {
	p := withPairing(t)
	device := doubles.NewDevice(code)
	p.typeCode(t, code)
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatal("the device was not answered")
	}
	p.clock.Advance(domain.TypedCodeLife)
	if _, err := p.prove(device, "A device"); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("a proof after the code's moment: %v", err)
	}
	if answered, _ := p.ask(t, doubles.NewDevice(code)); answered {
		t.Fatal("a code answered after its moment")
	}
	if state, _ := p.pairing.State(); state != acts.CodeUnanswered {
		t.Fatalf("after the moment: %v", state)
	}
	p.clock.Advance(domain.PairingOutcomeLife)
	if state, _ := p.pairing.State(); state != acts.NoCode {
		t.Fatalf("long after: %v", state)
	}
	if len(p.records.Devices()) != 0 {
		t.Fatal("a device was kept")
	}
}

// A code pairs one device. Whoever else it answered is left with nothing,
// and the device that was paired is told the same again if it asks again.
func TestACodePairsOneDevice(t *testing.T) {
	p := withPairing(t)
	device, second := doubles.NewDevice(code), doubles.NewDevice(code)
	p.typeCode(t, code)
	p.ask(t, device)
	p.ask(t, second)
	first, err := p.prove(device, "The first")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := p.prove(second, "The second"); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("a second device with the same code: %v", err)
	}
	if answered, _ := p.ask(t, doubles.NewDevice(code)); answered {
		t.Fatal("a code that paired a device answered another")
	}
	again, err := p.prove(device, "The first, again")
	if err != nil || again.Credential != first.Credential {
		t.Fatalf("the paired device asking again: %v", err)
	}
	wrong := bytes.Clone(device.Shared.DeviceProof())
	wrong[5] ^= 1
	if _, err := p.pairing.Prove(device.Session, wrong, nil); !errors.Is(err, domain.ErrNoPairing) {
		t.Fatalf("a wrong proof after the pairing: %v", err)
	}
	if kept := p.records.Devices(); len(kept) != 1 || kept[0].Name != "The first" {
		t.Fatalf("the devices kept: %+v", kept)
	}
	if _, err := p.devices.Who(first.Credential); err != nil {
		t.Fatalf("the paired device's credential: %v", err)
	}
}

func TestTheServersKeyIsMadeOnceAndHandedToEveryDevice(t *testing.T) {
	p := withPairing(t)
	first := p.paired(t, code, "The first")
	second := p.paired(t, otherCode, "The second")
	if !bytes.Equal(first.Server.Key, second.Server.Key) || p.keys.Made() != 1 {
		t.Fatalf("%d keys were made", p.keys.Made())
	}
	if first.Credential == second.Credential || len(p.records.Devices()) != 2 {
		t.Fatal("two devices are not two")
	}
}

func TestADeviceSaysANameThatCanBeShown(t *testing.T) {
	for name, said := range map[string][]byte{
		"no name":                introduction("", "tvos"),
		"spaces":                 introduction("   ", "tvos"),
		"a second line":          introduction("A device\nwith more", "tvos"),
		"a hidden mark":          introduction("A device‮", "tvos"),
		"a name without end":     introduction(strings.Repeat("n", domain.DeviceNameMaxCharacters+1), "tvos"),
		"a platform in capitals": introduction("A device", "TVOS"),
		"a platform without end": introduction("A device", strings.Repeat("a", 17)),
		"not an introduction":    []byte(`["A device"]`),
		"not JSON":               []byte(`A device`),
	} {
		p := withPairing(t)
		device := doubles.NewDevice(code)
		p.typeCode(t, code)
		p.ask(t, device)
		_, err := p.pairing.Prove(device.Session, device.Shared.DeviceProof(), device.Shared.SealByDevice(said))
		if !errors.Is(err, domain.ErrNotAName) {
			t.Errorf("%s: %v", name, err)
		}
		if len(p.records.Devices()) != 0 {
			t.Errorf("%s: a device was kept", name)
		}
	}
	p := withPairing(t)
	device := doubles.NewDevice(code)
	p.typeCode(t, code)
	p.ask(t, device)
	longest := strings.Repeat("é", domain.DeviceNameMaxCharacters)
	if _, err := p.pairing.Prove(device.Session, device.Shared.DeviceProof(), device.Shared.SealByDevice(introduction(longest, ""))); err != nil {
		t.Fatalf("the longest name, and no platform: %v", err)
	}
}

func TestWhatIsNotAMessageIsNotAnswered(t *testing.T) {
	p := withPairing(t)
	p.typeCode(t, code)
	device := doubles.NewDevice(code)
	lowOrder := make([]byte, cpace.MessageBytes)
	for name, ask := range map[string][2][]byte{
		"a short session":      {device.Session[:15], device.Asked},
		"a long session":       {append(bytes.Clone(device.Session), 0), device.Asked},
		"a short message":      {device.Session, device.Asked[:31]},
		"a long message":       {device.Session, append(bytes.Clone(device.Asked), 0)},
		"a point of low order": {device.Session, lowOrder},
		"nothing":              {nil, nil},
	} {
		if answered, _, _, err := p.pairing.Ask(ask[0], ask[1], home); answered || !errors.Is(err, domain.ErrNotAMessage) {
			t.Errorf("%s: answered %v, %v", name, answered, err)
		}
	}
	// None of them used up an answer.
	for range domain.TypedCodeAnswers {
		if answered, _ := p.ask(t, doubles.NewDevice(code)); !answered {
			t.Fatal("what was no message used up an answer")
		}
	}
}

func TestTheServerKeepsAtMostSoManyDevices(t *testing.T) {
	p := withPairing(t)
	for i := range domain.MaxDevices {
		if err := p.records.AddDevice(domain.Device{ID: string(rune('a'+i%26)) + string(rune('a'+i/26)), Name: "A device"}); err != nil {
			t.Fatal(err)
		}
	}
	if err := p.pairing.Type(p.token, code, "", home); !errors.Is(err, domain.ErrTooManyDevices) {
		t.Fatalf("a code typed with every place taken: %v", err)
	}
}

// Many devices proving at once with the right code make one device.
func TestProofsAtOnceMakeOneDevice(t *testing.T) {
	p := withPairing(t)
	p.typeCode(t, code)
	var devices []*doubles.Device
	for range domain.TypedCodeAnswers {
		device := doubles.NewDevice(code)
		if answered, proved := p.ask(t, device); !answered || !proved {
			t.Fatal("not answered")
		}
		devices = append(devices, device)
	}
	var wg sync.WaitGroup
	results := make([]error, len(devices))
	for i, device := range devices {
		wg.Go(func() { _, results[i] = p.prove(device, "A device") })
	}
	wg.Wait()
	made := 0
	for _, err := range results {
		if err == nil {
			made++
		} else if !errors.Is(err, domain.ErrNoPairing) {
			t.Fatal(err)
		}
	}
	if made != 1 || len(p.records.Devices()) != 1 || p.keys.Made() != 1 {
		t.Fatalf("%d proofs passed, %d devices kept, %d keys made", made, len(p.records.Devices()), p.keys.Made())
	}
}

// T4: a credential is looked up at every use, so a device that was taken
// back is refused at once.
func TestADeviceTakenBackIsRefusedAtOnce(t *testing.T) {
	p := withPairing(t)
	first := p.paired(t, code, "The first")
	second := p.paired(t, otherCode, "The second")
	who, err := p.devices.Who(first.Credential)
	if err != nil {
		t.Fatal(err)
	}
	if err := p.devices.TakeBack("made-up", who.ID); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("taking back without a sign-in: %v", err)
	}
	if _, err := p.devices.All("made-up"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("the devices without a sign-in: %v", err)
	}
	if err := p.devices.TakeBack(p.token, who.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := p.devices.Who(first.Credential); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("the credential of a device taken back: %v", err)
	}
	if _, err := p.devices.Who(second.Credential); err != nil {
		t.Fatalf("the other device: %v", err)
	}
	if err := p.devices.TakeBack(p.token, who.ID); !errors.Is(err, domain.ErrNoSuchDevice) {
		t.Fatalf("taking back twice: %v", err)
	}
	if all, _ := p.devices.All(p.token); len(all) != 1 || all[0].Name != "The second" {
		t.Fatalf("the devices left: %+v", all)
	}
}

// T4: only the whole credential is a device's.
func TestWhatIsNotACredential(t *testing.T) {
	p := withPairing(t)
	first := p.paired(t, code, "The first")
	second := p.paired(t, otherCode, "The second")
	id, secret, _ := strings.Cut(first.Credential, ".")
	otherID, otherSecret, _ := strings.Cut(second.Credential, ".")
	flipped := []byte(secret)
	flipped[len(flipped)-2] ^= 1
	for name, credential := range map[string]string{
		"nothing":                  "",
		"the id alone":             id,
		"the id and a dot":         id + ".",
		"the secret alone":         secret,
		"another device's secret":  id + "." + otherSecret,
		"another device's id":      otherID + "." + secret,
		"a secret one bit off":     id + "." + string(flipped),
		"a secret cut short":       id + "." + secret[:len(secret)-1],
		"a made-up device":         strings.Repeat("A", 22) + "." + secret,
		"a credential and more":    first.Credential + ".more",
		"a credential without end": strings.Repeat(first.Credential, 4),
		"the hash that is kept":    id + "." + base64.RawURLEncoding.EncodeToString(p.records.Devices()[0].Secret[:]),
	} {
		if _, err := p.devices.Who(credential); !errors.Is(err, domain.ErrNotPaired) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestTheDayADeviceWasLastUsedIsKept(t *testing.T) {
	p := withPairing(t)
	handover := p.paired(t, code, "A device")
	if used := p.records.Devices()[0].Used; used != "" {
		t.Fatalf("used before its first request: %q", used)
	}
	who, err := p.devices.Who(handover.Credential)
	if err != nil || who.Used != "2030-01-01" || p.records.Devices()[0].Used != "2030-01-01" {
		t.Fatalf("the day of the first use: %+v %v", who, err)
	}
	p.clock.Advance(36 * time.Hour)
	if who, _ := p.devices.Who(handover.Credential); who.Used != "2030-01-03" {
		t.Fatalf("the day of a later use: %q", who.Used)
	}
}

// T3, from outside: an answer is a guess at the code, and whoever asks
// without end would have every one of them before the device that shows the
// code. Askers on the network the code was typed from may be given any that
// is left; those elsewhere share a few, one to a network.
func TestATypedCodesAnswersAreSharedByNetwork(t *testing.T) {
	answered := func(p *pairingBench, shown string, from domain.From) bool {
		t.Helper()
		device := doubles.NewDevice(shown)
		got, _, _, err := p.pairing.Ask(device.Session, device.Asked, from)
		if err != nil {
			t.Fatal(err)
		}
		return got
	}
	at := func(address string) domain.From { return domain.CameFrom(netip.MustParseAddr(address)) }

	t.Run("typed at home, a flood from outside", func(t *testing.T) {
		p := withPairing(t)
		p.typeCode(t, code)
		if !answered(p, otherCode, outside) || answered(p, otherCode, outside) {
			t.Fatal("one network elsewhere: not one answer")
		}
		if !answered(p, otherCode, another) {
			t.Fatal("a second network elsewhere was not answered")
		}
		for _, more := range []domain.From{at("192.0.2.200"), outside, another, {}, domain.PassedOnBy(netip.MustParseAddr("192.0.2.80"))} {
			if answered(p, otherCode, more) {
				t.Fatalf("elsewhere was answered more than %d times: %v", domain.TypedCodeAnswersElsewhere, more)
			}
		}
		// What is left is the home's, every device of it.
		for range domain.TypedCodeAnswers - domain.TypedCodeAnswersElsewhere {
			if !answered(p, code, at("10.0.0.9")) {
				t.Fatal("a device at home was not answered")
			}
		}
		if answered(p, code, home) {
			t.Fatalf("a typed code answered more than %d", domain.TypedCodeAnswers)
		}
	})
	t.Run("the home asks first", func(t *testing.T) {
		p := withPairing(t)
		p.typeCode(t, code)
		for range domain.TypedCodeAnswers {
			if !answered(p, code, home) {
				t.Fatal("a device at home was not answered")
			}
		}
		if answered(p, otherCode, outside) {
			t.Fatal("elsewhere was answered past the code's few")
		}
	})
	t.Run("typed elsewhere, as a guest does at their link", func(t *testing.T) {
		p := withPairing(t)
		_, link := p.invited(t)
		// An IPv6 network is its first 64 bits: whoever has one address of it
		// has them all.
		guest, beside, flood := at("2001:db8:1:2::10"), at("2001:db8:1:2:ffff::1"), at("2001:db8:9:9::1")
		if err := p.pairing.TypeInvited(link, code, guest); err != nil {
			t.Fatal(err)
		}
		if !answered(p, otherCode, flood) || answered(p, otherCode, at("2001:db8:9:9::2")) {
			t.Fatal("an IPv6 network elsewhere: not one answer")
		}
		if !answered(p, otherCode, home) || answered(p, otherCode, outside) {
			t.Fatal("elsewhere: not two answers")
		}
		if !answered(p, code, beside) || !answered(p, code, guest) || answered(p, code, guest) {
			t.Fatal("the guest's own network: not the two that were left")
		}
	})
	t.Run("nobody knows where from", func(t *testing.T) {
		p := withPairing(t)
		if err := p.pairing.Type(p.token, code, "", domain.From{}); err != nil {
			t.Fatal(err)
		}
		// No place is no network to be beside.
		if !answered(p, code, domain.From{}) || answered(p, code, domain.From{}) {
			t.Fatal("askers from nowhere: not one answer")
		}
	})
}

// The owner is told which devices play at this moment, and from where: a
// signed-in owner alone, a play while it flows and no longer, and never a
// device that was taken back.
func TestTheOwnerIsToldWhichDevicesPlayNow(t *testing.T) {
	p := withPairing(t)
	p.paired(t, code, "The television")
	devices, err := p.devices.All(p.token)
	if err != nil || len(devices) != 1 {
		t.Fatalf("the devices: %v, %v", devices, err)
	}
	television := devices[0]

	if playing, err := p.devices.Playing(p.token); err != nil || len(playing) != 0 {
		t.Fatalf("with nothing playing: %v, %v", playing, err)
	}
	_, done, err := p.playing.Begin("a reference", television, domain.CollectionName)
	if err != nil {
		t.Fatal(err)
	}
	if playing, err := p.devices.Playing("made-up"); !errors.Is(err, domain.ErrNotSignedIn) || playing != nil {
		t.Fatalf("told to somebody who is not signed in: %v, %v", playing, err)
	}
	playing, err := p.devices.Playing(p.token)
	if err != nil || len(playing) != 1 || playing[0].Device.ID != television.ID || playing[0].Device.Name != "The television" || playing[0].From != domain.CollectionName {
		t.Fatalf("while it plays: %+v, %v", playing, err)
	}

	// Between two ranges it still plays; a moment after the last, no longer.
	done()
	if playing, _ := p.devices.Playing(p.token); len(playing) != 1 {
		t.Fatalf("between two ranges: %v", playing)
	}
	p.clock.Advance(domain.PlayHold)
	if playing, _ := p.devices.Playing(p.token); len(playing) != 0 {
		t.Fatalf("after it ended: %v", playing)
	}

	// A device that was taken back plays nothing, and is not told of.
	if _, _, err := p.playing.Begin("another reference", television, "media"); err != nil {
		t.Fatal(err)
	}
	if err := p.devices.TakeBack(p.token, television.ID); err != nil {
		t.Fatal(err)
	}
	if playing, _ := p.devices.Playing(p.token); len(playing) != 0 {
		t.Fatalf("after its device was taken back: %v", playing)
	}
}
