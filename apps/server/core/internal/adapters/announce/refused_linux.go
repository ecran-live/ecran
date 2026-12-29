package announce

import "syscall"

// refusal is what a send to the home's network fails with where the system
// does not let the server onto it: on Linux a firewall that drops what the
// machine sends says that it is not permitted.
var refusal error = syscall.EPERM
