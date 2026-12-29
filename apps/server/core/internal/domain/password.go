package domain

import "unicode/utf8"

const (
	// PasswordMinCharacters is the least a new password has. Nothing is
	// asked of what the characters are.
	PasswordMinCharacters = 12
	// PasswordMaxBytes bounds what is hashed: a password has an end.
	PasswordMaxBytes = 1024
)

// CheckNewPassword says whether a password may be chosen.
func CheckNewPassword(password string) error {
	if len(password) > PasswordMaxBytes {
		return ErrPasswordTooLong
	}
	if !utf8.ValidString(password) || utf8.RuneCountInString(password) < PasswordMinCharacters {
		return ErrPasswordTooShort
	}
	return nil
}
