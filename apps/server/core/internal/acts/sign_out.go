package acts

// SignOut ends a sign-in.
func (o *Owner) SignOut(token string) {
	o.sessions.Close(token)
}
