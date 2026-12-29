import Presentation
import Testing

/// How a profile's picture is drawn, the same on every device.
@MainActor
@Suite struct ProfilePicturesTests {
    @Test func everyPictureAProfileCanHaveIsDrawn() {
        for avatar in ProfileAvatars.all {
            #expect(ProfileAvatars.drawing(of: avatar.id) != nil, "the \(avatar.id) is drawn by nothing")
        }
        #expect(Set(ProfileAvatars.all.compactMap { ProfileAvatars.drawing(of: $0.id) }).count == ProfileAvatars.all.count)
    }

    @Test func aProfileWithNoPictureOrOneThisBuildDoesNotDrawHasItsLetter() {
        #expect(ProfileAvatars.drawing(of: nil) == nil)
        #expect(ProfileAvatars.drawing(of: "a picture of a later build") == nil)
    }

    @Test func theFirstColourIsTheBrandsAndEveryOtherIsItsOwn() {
        #expect(ProfileColours.tone(0) == nil)
        let others = (1..<ProfilesModel.colours).map { ProfileColours.tone($0) }
        #expect(!others.contains(nil))
        #expect(Set(others.compactMap { $0.map { "\($0.red) \($0.green) \($0.blue)" } }).count == ProfilesModel.colours - 1)
    }

    @Test func aNumberPastTheLastColourBeginsAgain() {
        #expect(ProfileColours.tone(ProfilesModel.colours) == nil)
        #expect(ProfileColours.tone(ProfilesModel.colours + 2) == ProfileColours.tone(2))
        #expect(ProfileColours.tone(-1) == ProfileColours.tone(ProfilesModel.colours - 1))
    }
}
