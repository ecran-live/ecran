package web

import (
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The devices are put under whose they are, the owner's first. A device
// whose guest is not there is nobody's: the records let none be kept, and
// were one there all the same it is listed apart, never among the owner's.
func TestADeviceWhoseGuestIsGoneIsNeverAmongTheOwners(t *testing.T) {
	guests := []guestView{{Guest: domain.Guest{ID: "ana", Name: "Ana"}}, {Guest: domain.Guest{ID: "ion", Name: "Ion"}}}
	devices := []domain.Device{
		{ID: "1", Name: "The television"},
		{ID: "2", Name: "A tablet", Guest: "ana"},
		{ID: "3", Name: "Left behind", Guest: "gone"},
		{ID: "4", Name: "A phone"},
	}
	groups := groupsOf(devices, guests, []acts.NowPlaying{{Device: devices[1], From: domain.CollectionName}})
	// Ion has no device, and so no group.
	if len(groups) != 3 {
		t.Fatalf("%d groups: %+v", len(groups), groups)
	}
	yours, anas, nobodys := groups[0], groups[1], groups[2]
	if yours.Guest != nil || yours.Nobodys || len(yours.Devices) != 2 || yours.Devices[0].Name != "The television" || yours.Devices[1].Name != "A phone" {
		t.Errorf("the owner's: %+v", yours)
	}
	if anas.Guest == nil || anas.Guest.ID != "ana" || len(anas.Devices) != 1 || !anas.Devices[0].Playing {
		t.Errorf("a guest's: %+v", anas)
	}
	if nobodys.Guest != nil || !nobodys.Nobodys || len(nobodys.Devices) != 1 || nobodys.Devices[0].Name != "Left behind" || nobodys.Devices[0].Playing {
		t.Errorf("nobody's: %+v", nobodys)
	}
}
