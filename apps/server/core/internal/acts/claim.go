package acts

import "ecran.live/server/internal/domain"

// Claim makes the server somebody's own: the first start's word and a
// password of their choosing. It signs them in.
//
// The password is looked at first, so that one the rules refuse costs no
// try at the word.
func (o *Owner) Claim(word, password, again string) (string, error) {
	if _, has := o.records.Owner(); has {
		return "", domain.ErrOwnerExists
	}
	if o.first == nil {
		return "", domain.ErrFirstStartClosed
	}
	if password != again {
		return "", domain.ErrPasswordsDiffer
	}
	if err := domain.CheckNewPassword(password); err != nil {
		return "", err
	}
	if err := o.first.Try(word, o.clock.Now()); err != nil {
		return "", err
	}
	hash, err := o.hasher.Hash(password)
	if err != nil {
		return "", err
	}
	now := o.clock.Now()
	if err := o.records.MakeOwner(domain.Owner{Password: hash, Since: now}); err != nil {
		return "", err
	}
	o.first.Close()
	return o.sessions.Open(now)
}
