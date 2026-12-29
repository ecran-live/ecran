import Domain
import Testing

@Suite struct LanguageCodeTests {
    @Test func everySpellingOfALanguageIsOne() {
        for (tags, code) in [(["eng", "en", "EN", "En"], "en"), (["rum", "ron", "ro"], "ro"), (["cze", "ces", "cs"], "cs"),
                             (["ger", "deu", "de"], "de"), (["fre", "fra", "fr"], "fr"), (["dut", "nld", "nl"], "nl"),
                             (["mac", "mkd", "mk"], "mk"), (["gre", "ell", "el"], "el"), (["chi", "zho", "zh"], "zh")] {
            for tag in tags { #expect(LanguageCode.canonical(tag) == code, "\(tag)") }
        }
    }

    @Test func aRegionIsKept() {
        #expect(LanguageCode.canonical("pt-BR") == "pt-br")
        #expect(LanguageCode.canonical("por_BR") == "pt-br")
        #expect(LanguageCode.base(of: "pt-br") == "pt")
        #expect(LanguageCode.base(of: "ro") == "ro")
    }

    @Test func aTagThatSaysNothingIsNoLanguage() {
        for tag in [nil, "", "und", "UND", "zxx", "mul"] { #expect(LanguageCode.canonical(tag) == nil) }
    }

    @Test func aCodeWithNoShortFormStaysAsItIs() {
        #expect(LanguageCode.canonical("fil") == "fil")
    }
}
