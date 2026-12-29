//go:build !darwin && !linux

package announce

// refusal is what a send to the home's network fails with where the system
// does not let the server onto it. No such answer is known of this system:
// what fails there is said as a failure.
var refusal error
