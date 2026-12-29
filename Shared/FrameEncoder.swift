import CoreImage
import ImageIO

final class FrameEncoder {
    // Extension hanya dapat kira-kira 50 MB memori, jadi jangan simpan cache.
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    func jpeg(from buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation,
              quality: FrameQuality) -> Data? {
        let longSide: CGFloat = quality == .sharp ? 1600 : 960
        let compression: CGFloat = quality == .sharp ? 0.6 : 0.5

        var image = CIImage(cvPixelBuffer: buffer).oriented(orientation)
        let scale = min(1, longSide / max(image.extent.width, image.extent.height))
        if scale < 1 {
            image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            image = image.cropped(to: CGRect(x: 0, y: 0,
                                             width: floor(image.extent.width),
                                             height: floor(image.extent.height)))
        }
        let key = CIImageRepresentationOption(
            rawValue: kCGImageDestinationLossyCompressionQuality as String)
        return context.jpegRepresentation(of: image, colorSpace: colorSpace,
                                          options: [key: compression])
    }
}
