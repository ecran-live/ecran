import CoreImage.CIFilterBuiltins
import SwiftUI

/// An address as a picture that a phone's camera reads, with a line under
/// it that says so. Nothing where it cannot be drawn: the address stands
/// beside it in words.
struct CodePicture: View {
    let address: URL
    let says: String

    var body: some View {
        if let picture = Self.picture(of: address) {
            VStack(spacing: 16) {
                Image(decorative: picture, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 330, height: 330)
                    .padding(18)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                Text(says)
                    .font(.system(size: 25))
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// A QR code, black on white.
    private static func picture(of address: URL) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(address.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let small = filter.outputImage else { return nil }
        let large = small.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        return CIContext().createCGImage(large, from: large.extent)
    }
}
