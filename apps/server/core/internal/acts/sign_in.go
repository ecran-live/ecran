package acts

import "ecran.live/server/internal/domain"

// SignIn takes the owner's password, from where it was sent, and hands out a
// sign-in's token.
func (o *Owner) SignIn(password string, from domain.From) (string, error) {
	if err := o.verify(password, from); err != nil {
		return "", err
	}
	return o.sessions.Open(o.clock.Now())
}
