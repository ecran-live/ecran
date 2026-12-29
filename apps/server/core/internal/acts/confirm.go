package acts

import "ecran.live/server/internal/domain"

// Confirm takes the password again inside a sign-in, for the act that comes
// next and widens the server.
func (o *Owner) Confirm(token, password string, from domain.From) error {
	if _, signedIn := o.Who(token); !signedIn {
		return domain.ErrNotSignedIn
	}
	if err := o.verify(password, from); err != nil {
		return err
	}
	o.sessions.Asked(token, o.clock.Now())
	return nil
}
