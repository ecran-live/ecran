package domain

import (
	"errors"
	"fmt"
	"time"
)

var (
	// ErrOwnerExists: the server has an owner, and only one.
	ErrOwnerExists = errors.New("the server has an owner already")
	// ErrNoOwner: the server has no owner yet.
	ErrNoOwner = errors.New("the server has no owner yet")
	// ErrFirstStartClosed: the first start's word is no longer taken, until
	// the server is started again.
	ErrFirstStartClosed = errors.New("the first start is closed until the server is started again")
	// ErrWrongWord: not the first start's word.
	ErrWrongWord = errors.New("that is not the word")
	// ErrWrongPassword: not the owner's password.
	ErrWrongPassword = errors.New("that is not the password")
	// ErrPasswordTooShort and ErrPasswordTooLong: a new password's bounds.
	ErrPasswordTooShort = fmt.Errorf("a password has at least %d characters", PasswordMinCharacters)
	ErrPasswordTooLong  = fmt.Errorf("a password has at most %d bytes", PasswordMaxBytes)
	// ErrPasswordsDiffer: a new password typed twice, not the same.
	ErrPasswordsDiffer = errors.New("the two passwords are not the same")
	// ErrNotSignedIn: no session, or one that has ended.
	ErrNotSignedIn = errors.New("not signed in")
	// ErrAskAgain: the act widens the server, and the password was not
	// given a moment ago.
	ErrAskAgain = errors.New("the password is asked for again before this")

	// ErrNotACode: not a code a device shows.
	ErrNotACode = fmt.Errorf("a code is the %d digits a device shows", CodeDigits)
	// ErrNotAMessage: not a message of the pairing's.
	ErrNotAMessage = errors.New("that is not a message of the pairing's")
	// ErrNoPairing: no pairing stands that the proof could be of, or the
	// proof is not the one that was due. One answer for both: whoever sent
	// it learns nothing from which it was.
	ErrNoPairing = errors.New("no pairing stands for that proof")
	// ErrNotAName: not a name a device may give itself.
	ErrNotAName = fmt.Errorf("a device's name is one line of at most %d characters", DeviceNameMaxCharacters)
	// ErrNotPaired: no credential, or one that is no device's of this server.
	ErrNotPaired = errors.New("that is not a device of this server's")
	// ErrNoSuchDevice: no device has that id.
	ErrNoSuchDevice = errors.New("there is no such device")
	// ErrDeviceExists: a device has that id already.
	ErrDeviceExists = errors.New("there is such a device already")
	// ErrTooManyDevices: the server keeps no more devices than MaxDevices.
	ErrTooManyDevices = fmt.Errorf("the server keeps at most %d devices: take one back first", MaxDevices)
	// ErrServerKeyExists: the server has its key, and only one.
	ErrServerKeyExists = errors.New("the server has its key already")

	// ErrNotAGuestName: not a name the owner may give a guest.
	ErrNotAGuestName = fmt.Errorf("a guest's name is one line of at most %d characters", GuestNameMaxCharacters)
	// ErrNotALastDay: not a day a guest may be let in until.
	ErrNotALastDay = errors.New("a guest's last day is today or later, and at most a year ahead")
	// ErrSeesNothing: a guest who would be shown nothing at all.
	ErrSeesNothing = errors.New("choose at least one thing your guest sees")
	// ErrNotSaidWhose: there are guests, and it was not said whose the device
	// is. It is never taken for the owner's, who sees everything.
	ErrNotSaidWhose = errors.New("say whose device it is: yours, or a guest's")
	// ErrNoSuchGuest: no guest has that id.
	ErrNoSuchGuest = errors.New("there is no such guest")
	// ErrTooManyGuests: the server keeps no more guests than MaxGuests.
	ErrTooManyGuests = fmt.Errorf("the server keeps at most %d guests: take one back first", MaxGuests)
	// ErrGuestOver: the device is a guest's whose last day has ended. Its
	// credential still stands, for the owner may give them another day.
	ErrGuestOver = errors.New("that guest's last day has ended")
	// ErrInvitationOver: no link stands with that secret: it was used, taken
	// back, replaced, left for too long, or made up. One answer for all of
	// them.
	ErrInvitationOver = errors.New("this invitation is over: ask for another link")
	// ErrAnotherPairing: somebody else's code stands, and a guest's does not
	// take its place.
	ErrAnotherPairing = errors.New("another device is being paired: try again in a minute")

	// ErrNotAProfile: not a profile as a device may say one: its id, its
	// name, its colour or its picture is not what one may be.
	ErrNotAProfile = fmt.Errorf("a profile has an id, a name of at most %d characters, one of %d colours and a picture's name or none", ProfileNameMaxCharacters, ProfileColours)
	// ErrTooManyProfiles: a home, and a guest, has no more profiles than
	// ProfilesMost.
	ErrTooManyProfiles = fmt.Errorf("a home, and a guest, has at most %d profiles", ProfilesMost)
	// ErrProfileNameTaken: another profile of the same home, or of the same
	// guest, has that name.
	ErrProfileNameTaken = errors.New("another profile has that name")
	// ErrNoSuchProfile: no profile has that id.
	ErrNoSuchProfile = errors.New("there is no such profile")
	// ErrNotAStanding: not a place as a device may say one: its state is none
	// of the three, it stands outside its length, or it does not say how
	// long ago it was so.
	ErrNotAStanding = fmt.Errorf("a place is left at a second inside its length, watched or forgotten, and says how long ago; at most %d are told at once", StandingsToldMost)
	// ErrNotAMark: not a mark as a server hands one out.
	ErrNotAMark = errors.New("a mark is a few small letters, digits and dashes")
	// ErrStandingsUnreadable: what is kept of a profile's places cannot be
	// taken as places. It was set aside as it is, by its file's name, and
	// the profile begins again with none.
	ErrStandingsUnreadable = errors.New("what was kept of a profile's places cannot be read as places, and was set aside as it is")
	// ErrNotALine: not a line of a history: its id is none, it is of no
	// play that was left or watched, or it is on no device.
	ErrNotALine = errors.New("a line of the history has an id of the server's own, and is a play that was left or watched, on a device")
	// ErrHistoryUnreadable: what is kept of a profile's history cannot be
	// taken as one. It is set aside as it is, by its file's name, and the
	// profile's history begins again with its next play.
	ErrHistoryUnreadable = errors.New("what was kept of a profile's history cannot be read as one, and was set aside as it is")
	// ErrNotAListLine: not a line of a list as a device may say one: its
	// title is no film and no series, it says neither that the title is on
	// nor that it was taken off, or it does not say how long ago.
	ErrNotAListLine = fmt.Errorf("a line of a list is a film or a series, on or off, and says how long ago; at most %d are told at once", MyListToldMost)
	// ErrListUnreadable: what is kept of a profile's list cannot be taken
	// as one. It is set aside as it is, by its file's name, and the list
	// begins again with what its devices tell.
	ErrListUnreadable = errors.New("what was kept of a profile's list cannot be read as one, and was set aside as it is")
	// ErrNotAChoice: not a choice as a device may say one: a language, a
	// size or a track's words outside their bounds, a title that is none,
	// nothing chosen at all, or no word of how long ago.
	ErrNotAChoice = fmt.Errorf("a choice is of the subtitles, of how they are drawn, of intros, or of a title's tracks, each within its bounds, and says how long ago; the tracks of at most %d titles are told at once", TrackChoicesToldMost)
	// ErrChoicesUnreadable: what is kept of a profile's choices cannot be
	// taken as choices. It is set aside as it is, by its file's name, and
	// the profile begins again with what its devices tell.
	ErrChoicesUnreadable = errors.New("what was kept of a profile's choices cannot be read as choices, and was set aside as it is")
	// ErrNoLinkName: the server has no name with https:// that a link could
	// be opened under.
	ErrNoLinkName = errors.New("a link needs a name of the server's with https://, which whoever runs it puts in ECRAN_ORIGINS")

	// ErrNotAPluginName: not a name the operator may give a plugin.
	ErrNotAPluginName = errors.New("a plugin's name is 2 to 32 small letters, digits and dashes, beginning with a letter")
	// ErrNotAPluginAddress: not where a plugin may listen.
	ErrNotAPluginAddress = errors.New("a plugin's address is http://, a host and a port, on this machine or the home's network")
	// ErrNotAPluginKey: not a key a server and a plugin may share.
	ErrNotAPluginKey = fmt.Errorf("a plugin's key is one line of %d visible characters or more", PluginKeyMinBytes)
	// ErrNoSuchPlugin: the operator named no plugin by that name, or it is
	// not on.
	ErrNoSuchPlugin = errors.New("there is no such plugin")
	// ErrPluginAnswersNothing: the plugin says it answers none of the kinds
	// this server asks.
	ErrPluginAnswersNothing = errors.New("the plugin answers nothing this server asks")
	// ErrTooManyPlugins: the server keeps no more plugins on than MaxPlugins.
	ErrTooManyPlugins = fmt.Errorf("the server keeps at most %d plugins on: take one out first", MaxPlugins)
	// ErrSecretExists: the server has its secret, and only one.
	ErrSecretExists = errors.New("the server has its secret already")

	// ErrNotATitle: not a film, or a series and one of its episodes, as the
	// contract names them.
	ErrNotATitle = errors.New("that is not a title the server can ask about")
	// ErrNotAReference: not a reference this server handed to this device.
	ErrNotAReference = errors.New("that is not a reference this server handed to this device")
	// ErrReferenceEnded: the reference's day is over, or its plugin is no
	// longer on.
	ErrReferenceEnded = errors.New("that reference has ended")
	// ErrUnavailable: a plugin was asked and none answered.
	ErrUnavailable = errors.New("no plugin answered")

	// ErrNotARange: not one range of a file's bytes, as a play asks for it.
	ErrNotARange = errors.New("that is not one range of a file's bytes")
	// ErrBusy: the device has as many plays flowing as it may, or the play
	// as many connections.
	ErrBusy = fmt.Errorf("a device, or a guest, plays at most %d versions at once, each on at most %d connections", PlaysAtOnce, PlayConnectionsMost)
	// ErrPlayCut: the play was ended while it went on: its device or its
	// guest was taken back, the guest's last day ended, or its plugin was
	// taken out.
	ErrPlayCut = errors.New("the play was ended: its device or guest was taken back, or its plugin taken out")
	// ErrNotYet: the plugin says it does not have the version's bytes yet.
	ErrNotYet = errors.New("the plugin does not have the version's bytes yet")
	// ErrVersionGone: the plugin says the version is no longer there.
	ErrVersionGone = errors.New("the plugin says the version is no longer there")
	// ErrPlayRefused: the plugin refuses to play the version.
	ErrPlayRefused = errors.New("the plugin refuses to play the version")

	// What went wrong with a plugin: said on the owner's page and in the
	// log, never to a device, and never with the plugin's own words.

	// ErrPluginSilent: no connection could be made to it.
	ErrPluginSilent = errors.New("the plugin cannot be reached")
	// ErrPluginSlow: it did not answer within its time.
	ErrPluginSlow = errors.New("the plugin did not answer in time")
	// ErrPluginWrong: its answer is not one of its kind.
	ErrPluginWrong = errors.New("the plugin's answer is not one of its kind")
	// ErrPluginBusy: it has as many questions as it is asked at once.
	ErrPluginBusy = errors.New("the plugin has as many questions as it is given at once")
	// ErrNotOnThisMachine: its address, as it was looked up, is neither this
	// machine's nor the home's network's.
	ErrNotOnThisMachine = errors.New("the plugin's address is neither on this machine nor on the home's network")

	// ErrFileTooLarge: a file plugin's text that is larger than a box is
	// handed.
	ErrFileTooLarge = errors.New("the file is larger than a box is handed")
	// ErrBoxEnded: a file did not answer within its time, and its box was
	// ended.
	ErrBoxEnded = errors.New("the file did not answer in time")
	// ErrBoxFell: a file's box broke before it answered: its process fell,
	// or said something that is not a box's to say. Nothing of it is kept.
	ErrBoxFell = errors.New("the file's box broke before it answered")

	// What a fetch for a file plugin comes to when it is not made, or has no
	// answer. Each is told to the file as it stands, and may come back in
	// what the file says as it fails: so each is the server's own sentence,
	// and none carries an address, a name or a byte of anybody else's.

	// ErrNotAFetchAddress: not an address a file may ask for.
	ErrNotAFetchAddress = errors.New("an address to fetch is https://, a host the file was approved for and a path: no user, no port but 443, and what stands after a ? written in visible ASCII")
	// ErrFetchHostNotApproved: an address of a host the file was not
	// approved for.
	ErrFetchHostNotApproved = errors.New("the address's host is not one the file was approved for: a file fetches from the hosts its head names, each by its exact name")
	// ErrFetchNotOnTheInternet: the host's address, as it was looked up, is
	// not one of the internet's.
	ErrFetchNotOnTheInternet = errors.New("the host's address is not one of the internet's: nothing is fetched from this machine, the home's network or an address set aside")
	// ErrFetchNoSuchHost: the host's name has no address.
	ErrFetchNoSuchHost = errors.New("the host's name was not found")
	// ErrFetchNotTrusted: the host showed no certificate the server trusts
	// for its name.
	ErrFetchNotTrusted = errors.New("the host's certificate is not one the server trusts for its name")
	// ErrFetchSilent: no connection, or no answer that is one of HTTP's.
	ErrFetchSilent = errors.New("the host could not be reached, or did not answer as a web server does")
	// ErrFetchSlow: the fetch was not done within FetchWait.
	ErrFetchSlow = fmt.Errorf("the host did not answer whole within %d seconds", FetchWait/time.Second)
	// ErrFetchPacked: the host packed its answer, which is not asked for.
	ErrFetchPacked = errors.New("the host packed its answer, which the server does not ask for and does not unpack")
	// ErrFetchTooLarge: the host's answer is larger than FetchedMost.
	ErrFetchTooLarge = fmt.Errorf("the host's answer is larger than %d MiB", FetchedMost>>20)
	// ErrFetchCutShort: the host's answer ended before it was whole.
	ErrFetchCutShort = errors.New("the host's answer ended before it was whole")

	// ErrNotARelease: a text that is no list of a release.
	ErrNotARelease = errors.New("what was answered is no list of a release")
	// ErrUpdatesNone: the update feed answered, and gave no list.
	ErrUpdatesNone = errors.New("the update feed has no list of a release to give")
	// ErrUpdatesTooLarge: the answer is larger than UpdatesMost.
	ErrUpdatesTooLarge = fmt.Errorf("the update feed answered more than %d KiB, which is no list of a release", UpdatesMost>>10)
	// ErrUpdatesNotSigned: the answer is not a list with a signature by a
	// key the server was built with. Every way it is not is this one.
	ErrUpdatesNotSigned = errors.New("what the update feed answered is not signed by a key of the project's")
	// ErrUpdatesOlder: a list of a version below one the feed gave before.
	ErrUpdatesOlder = errors.New("the update feed answered the list of an older version than it gave before")
	// ErrUpdatesOtherKind: a stable release's list where the newest beta's
	// is asked for, or the other way round.
	ErrUpdatesOtherKind = errors.New("the update feed answered the list of a release of the other kind than was asked for")
	// ErrFetchOtherSize: the host's answer is not of the size that was
	// asked for.
	ErrFetchOtherSize = errors.New("the host's answer is not of the size the file has")
	// ErrUpdateFileSlow: a release's file was not whole within
	// UpdateFileWait.
	ErrUpdateFileSlow = fmt.Errorf("the update feed did not give the file whole within %d minutes", UpdateFileWait/time.Minute)
	// ErrUpdateFileNotThere: the update feed has no such file of the
	// release.
	ErrUpdateFileNotThere = errors.New("the update feed does not have the file of that version")
	// ErrUpdateFileOther: what was fetched is not the file the signed list
	// names, by its size or its hash. It is kept nowhere.
	ErrUpdateFileOther = errors.New("what the update feed gave is not the file that the project's signed list names, and was thrown away")
	// ErrUpdateFileTooLarge: the list's line says more than UpdateFileMost.
	ErrUpdateFileTooLarge = fmt.Errorf("the file of that version is larger than %d MiB, which the server does not fetch", UpdateFileMost>>20)
	// ErrUpdateFileNotKept: the file could not be written beside the
	// records.
	ErrUpdateFileNotKept = errors.New("the file could not be kept beside the records: the log says why")
	// ErrNoInstaller: nothing installs a newer version where this server
	// runs.
	ErrNoInstaller = errors.New("nothing installs a newer version where this server runs: it is installed as this one was")
	// ErrNothingFetched: no file of a newer version is kept, to install.
	ErrNothingFetched = errors.New("no newer version is fetched, to install")
	// ErrNothingToFetch: the owner is told of no version whose file could
	// be fetched.
	ErrNothingToFetch = errors.New("there is no newer version to fetch")
	// ErrNotAnInstaller: a word for what installs the server that is none.
	ErrNotAnInstaller = errors.New("not a word for what installs the server on this system")
	// ErrUpdatesRuled: whoever started the server switched the asking off,
	// and the page chooses nothing of it.
	ErrUpdatesRuled = errors.New("whether the server asks for updates was said when it was started (ECRAN_UPDATES), and is not chosen here")
	// ErrUpdatesNoRelease: a server that is no release asks nobody.
	ErrUpdatesNoRelease = errors.New("this server is no release of the project's, and asks for no updates")
	// ErrNotAnUpdateChoice: a form's words are not ones the page offers.
	ErrNotAnUpdateChoice = errors.New("that is no choice the page offers")
)

// TooMany is the answer to a guest's question past what a guest may ask.
// Nothing was asked of anybody.
type TooMany struct {
	Wait time.Duration
}

func (e *TooMany) Error() string {
	return fmt.Sprintf("a guest asked more than a guest may: wait %s", e.Wait.Round(time.Second))
}

// TooSoon is the answer to a sign-in tried while the wait after a failed one
// still runs. The password is not looked at.
type TooSoon struct {
	Wait time.Duration
}

func (e *TooSoon) Error() string {
	return fmt.Sprintf("too many wrong passwords: wait %s", e.Wait.Round(time.Second))
}
