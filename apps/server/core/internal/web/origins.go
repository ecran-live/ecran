package web

import (
	"fmt"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
)

// Origins are the names the operator said the server is reached by, each
// with its scheme: "https://ecran.example.com".
//
// They are what a request's Host is held to, beside addresses and localhost,
// and how the server knows that a request came over HTTPS through a proxy
// without believing a header anybody can send.
type Origins struct {
	schemes map[string]string
	// encrypted are those with https, in the order the operator gave.
	encrypted []string
}

// ParseOrigins reads a list of origins, a comma between two.
func ParseOrigins(list string) (Origins, error) {
	origins := Origins{schemes: map[string]string{}}
	for _, entry := range strings.Split(list, ",") {
		entry = strings.TrimSpace(entry)
		if entry == "" {
			continue
		}
		u, err := url.Parse(entry)
		if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" || u.User != nil ||
			(u.Path != "" && u.Path != "/") || u.RawQuery != "" || u.Fragment != "" {
			return Origins{}, fmt.Errorf("%q is not an origin: write a scheme and a name, as in https://ecran.example.com", entry)
		}
		host := strings.ToLower(u.Host)
		if u.Scheme == "https" {
			host = strings.TrimSuffix(host, ":443")
		} else {
			host = strings.TrimSuffix(host, ":80")
		}
		if _, had := origins.schemes[host]; !had && u.Scheme == "https" {
			origins.encrypted = append(origins.encrypted, "https://"+host)
		}
		origins.schemes[host] = u.Scheme
	}
	return origins, nil
}

// Answers says whether the server answers to a request's Host: an address,
// localhost, or a name the operator set. A page on another site that points
// a name of its own at the server's address is turned away here.
func (o Origins) Answers(host string) bool {
	if host == "" {
		return false
	}
	if _, set := o.schemes[strings.ToLower(host)]; set {
		return true
	}
	name := host
	if h, _, err := net.SplitHostPort(host); err == nil {
		name = h
	}
	name = strings.TrimSuffix(strings.TrimPrefix(name, "["), "]")
	if strings.EqualFold(name, "localhost") {
		return true
	}
	_, err := netip.ParseAddr(name)
	return err == nil
}

// encryptedName says whether a Host is a name the operator gave with
// https://.
func (o Origins) encryptedName(host string) bool {
	return o.schemes[strings.ToLower(host)] == "https"
}

// Encrypted are the names the server is reached by over HTTPS, under a
// certificate the system vouches for, as a link is written with them.
func (o Origins) Encrypted() []string { return o.encrypted }

// Own is the origin a request came to, as the browser that sent it sees it.
func (o Origins) Own(r *http.Request) string {
	if r.TLS != nil {
		return "https://" + r.Host
	}
	if scheme, set := o.schemes[strings.ToLower(r.Host)]; set {
		return scheme + "://" + r.Host
	}
	return "http://" + r.Host
}

// Secure says whether a request came over HTTPS: on a connection the server
// encrypted itself, or under a name given with https://, which only what
// the operator's proxy passed on gets past the guard before this.
func (o Origins) Secure(r *http.Request) bool {
	return strings.HasPrefix(o.Own(r), "https://")
}
