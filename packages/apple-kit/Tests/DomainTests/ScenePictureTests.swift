import Domain
import Foundation
import Testing

/// The picture over the knob is the scene under it, or none.
@Suite struct ScenePictureTests {
    private func picture(at seconds: Double) -> ScenePicture {
        ScenePicture(at: seconds, width: 2, height: 1, pixels: Data(count: 8))
    }

    @Test func aKeyframeAtThePlaceOrALittleBeforeItIsThatPlacesPicture() {
        #expect(picture(at: 600).shows(600))
        // A film from a disc has a keyframe every 10 s at the longest.
        #expect(picture(at: 600).shows(610))
        #expect(picture(at: 600).shows(630))
    }

    @Test func aKeyframeFromAnotherPartOfTheFileIsNot() {
        // What a reader gives where the file has a hole: far before.
        #expect(!picture(at: 600).shows(631))
        #expect(!picture(at: 600).shows(1000))
        // And never one from after the place by more than a moment.
        #expect(picture(at: 600).shows(599.5))
        #expect(!picture(at: 600).shows(598))
    }
}
