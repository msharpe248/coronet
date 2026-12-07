// Rewrites a PNG without an alpha channel, which App Store Connect requires.
// With a canvas size, the picture (a Mac window with its shadow) is centred on a plain
// backdrop of that size; the canvas doubles on a Retina display.
// usage: swift flatten.swift <in.png> <out.png> [1440x900]
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 3,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
else {
    FileHandle.standardError.write(Data("usage: flatten.swift <in.png> <out.png> [1440x900]\n".utf8))
    exit(1)
}

var width = image.width, height = image.height
if arguments.count > 3 {
    let canvas = arguments[3].split(separator: "x").compactMap { Int($0) }
    let scale = Double(image.width) > Double(canvas[0]) * 1.4 ? 2 : 1
    width = canvas[0] * scale
    height = canvas[1] * scale
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let backdrop = CGGradient(
    colorsSpace: space,
    colors: [CGColor(srgbRed: 0.93, green: 0.90, blue: 0.84, alpha: 1), CGColor(srgbRed: 0.84, green: 0.80, blue: 0.72, alpha: 1)] as CFArray,
    locations: [0, 1])!
context.drawLinearGradient(backdrop, start: CGPoint(x: 0, y: height), end: .zero, options: [])
context.draw(image, in: CGRect(x: (width - image.width) / 2, y: (height - image.height) / 2, width: image.width, height: image.height))

let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
exit(CGImageDestinationFinalize(destination) ? 0 : 1)
