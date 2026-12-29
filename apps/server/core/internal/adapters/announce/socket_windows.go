//go:build windows

package announce

import "syscall"

// heardHere has what the server sends heard on its own machine too, where
// the system's responder and another server may be: Go turns that off. And it
// sends as far as RFC 6762 (section 11) has every responder send, which older
// askers look at; no router passes it on, whatever it says.
func heardHere(socket uintptr) error {
	if err := syscall.SetsockoptInt(syscall.Handle(socket), syscall.IPPROTO_IP, syscall.IP_MULTICAST_LOOP, 1); err != nil {
		return err
	}
	return syscall.SetsockoptInt(syscall.Handle(socket), syscall.IPPROTO_IP, syscall.IP_MULTICAST_TTL, 255)
}
