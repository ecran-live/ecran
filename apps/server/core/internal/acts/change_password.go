package acts

import "ecran.live/server/internal/domain"

// ChangePassword gives the owner another password. The present one must have
// been given a moment ago in the same sign-in, and every other sign-in ends.
func (o *Owner) ChangePassword(token, password, again string) error {
	now := o.clock.Now()
	session, signedIn := o.sessions.Find(token, now)
	if !signedIn {
		return domain.ErrNotSignedIn
	}
	if !session.JustAsked(now) {
		return domain.ErrAskAgain
	}
	if password != again {
		return domain.ErrPasswordsDiffer
	}
	if err := domain.CheckNewPassword(password); err != nil {
		return err
	}
	owner, has := o.records.Owner()
	if !has {
		return domain.ErrNoOwner
	}
	hash, err := o.hasher.Hash(password)
	if err != nil {
		return err
	}
	owner.Password = hash
	if err := o.records.ChangeOwner(owner); err != nil {
		return err
	}
	o.sessions.CloseOthers(token)
	return nil
}
