package piece

import (
	"strconv"
	"strings"
)

// The addresses the app opens in a browser. Each is the server on this very
// machine: nothing the server wrote sends a browser anywhere else.

// Here is where a browser on this machine opens the server, where nobody
// told the server another port.
const Here = "http://localhost:32726/"

// Local is an address the server wrote for this machine, where it is one:
// `http://localhost:<a port>/` to the letter, and nothing else.
func Local(text string) (string, bool) {
	digits, ok := strings.CutPrefix(text, "http://localhost:")
	if !ok {
		return "", false
	}
	digits, ok = strings.CutSuffix(digits, "/")
	if !ok || digits == "" || len(digits) > 5 {
		return "", false
	}
	// A port as it is written: a number that begins with no nought and no
	// sign.
	for i := 0; i < len(digits); i++ {
		if digits[i] < '0' || digits[i] > '9' || i == 0 && digits[i] == '0' {
			return "", false
		}
	}
	if port, err := strconv.Atoi(digits); err != nil || port > 65535 {
		return "", false
	}
	return text, true
}

// PageWithWord is the first start's page with its word, which fills the
// page's field. What is no word is not put into an address.
func PageWithWord(here, word string) string {
	if !CouldBeAWord(word) {
		return here
	}
	return here + "?word=" + word
}

// Page is a page of the server's: "server" for the page "This server".
func Page(here, path string) string {
	return here + path
}
