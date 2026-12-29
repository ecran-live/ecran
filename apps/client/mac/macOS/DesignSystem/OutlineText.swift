import CoreGraphics

/// Outlines written as text, the way the brand's file writes the word:
/// moves (M), lines (L) and quadratic curves (Q) to absolute places, each
/// contour closed (Z). Nothing else is read.
enum OutlineText {
    static func path(_ text: String) -> CGPath {
        let path = CGMutablePath()
        var command: Character = " "
        var numbers: [CGFloat] = []
        var digits = ""

        func endNumber() {
            if let value = Double(digits) { numbers.append(value) }
            digits = ""
        }
        func place(_ index: Int) -> CGPoint { CGPoint(x: numbers[index], y: numbers[index + 1]) }
        func endCommand() {
            endNumber()
            switch command {
            case "M" where numbers.count >= 2:
                path.move(to: place(0))
            case "L":
                for index in stride(from: 0, to: numbers.count - 1, by: 2) { path.addLine(to: place(index)) }
            case "Q":
                for index in stride(from: 0, to: numbers.count - 3, by: 4) { path.addQuadCurve(to: place(index + 2), control: place(index)) }
            case "Z":
                path.closeSubpath()
            default:
                break
            }
            numbers = []
        }

        for character in text {
            if character.isLetter {
                endCommand()
                command = character
            } else if character == "," || character == " " {
                endNumber()
            } else if character == "-", !digits.isEmpty {
                // A minus begins the next number, where nothing else parts them.
                endNumber()
                digits = "-"
            } else {
                digits.append(character)
            }
        }
        endCommand()
        return path
    }
}
