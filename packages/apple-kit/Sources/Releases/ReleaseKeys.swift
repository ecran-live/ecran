/// The project's own keys, which a build carries: the keys a release's
/// list is held to. A build that carries none trusts no list.
///
/// The lines are those of the server's file of keys
/// (`apps/server/core/internal/signed/keys`), the key in use and the
/// spare, and a test of the server's holds the two equal: a key that
/// changes there changes here, in the same commit.
public enum ReleaseKeys {
    static let lines = """
    releases@ecran.live ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEQHY5CAJo4wl+iQNu6O+g2am9xq0zcleTllVxqS68BD
    releases@ecran.live ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILQF/jG8EpGSBrZg+e3JraY4FbL4IbEOZfoNdJzo/VKB
    """

    /// The keys, read; none where a line of them is no key.
    public static let projects: [ReleaseKey] = ReleaseSignature.keys(lines) ?? []
}
