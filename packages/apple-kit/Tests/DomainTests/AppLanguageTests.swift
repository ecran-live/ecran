import Domain
import Testing

@Suite struct AppLanguageTests {
    @Test(arguments: [
        (["ro-RO", "en-GB"], AppLanguage.romanian),
        (["ro"], .romanian),
        (["en-US", "ro-RO"], .english),
        // The first the app speaks, past the ones it does not.
        (["de-DE", "ro-RO", "en-GB"], .romanian),
        (["fr-FR", "de-DE"], .english),
        ([], .english),
        (["RO_ro"], .romanian),
        // "rom" is no tag of Romanian, and neither is a longer word that begins like it.
        (["romansh"], .english),
    ])
    func theDevicesFirstLanguageThatTheAppSpeaksAndEnglishWhereItSpeaksNone(preferred: [String], language: AppLanguage) {
        #expect(AppLanguage.ofDevice(preferred: preferred) == language)
    }
}
