package announce

import "syscall"

// refusal is what a send to the home's network fails with where the system
// does not let the server onto it. macOS asks its person once whether a
// program may reach the local network, and until the answer is yes says
// that there is no way to the host.
var refusal error = syscall.EHOSTUNREACH
