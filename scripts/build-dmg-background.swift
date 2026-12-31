import AppKit

// Figma 8997:10056 specifies a 640 × 400 pt Finder window, including its title bar.
let width: CGFloat = 640
let height: CGFloat = 368
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(width * 2), pixelsHigh: Int(height * 2),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError("Cannot create installation background") }
bitmap.size = NSSize(width: width, height: height)
let context = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
NSColor(srgbRed: 242/255, green: 242/255, blue: 247/255, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: width, height: height).fill()

guard let arrow = NSImage(contentsOfFile: CommandLine.arguments[2]) else {
    fatalError("Missing installation arrow")
}
arrow.draw(in: NSRect(x: 293, y: 220, width: 53.3333, height: 20))

let captionColor = NSColor(srgbRed: 105/255, green: 112/255, blue: 122/255, alpha: 1)
guard let chineseFont = NSFont(name: "PingFangSC-Regular", size: 9) else {
    fatalError("PingFang SC is required to render the installation window")
}
let name = NSAttributedString(string: "Loom", attributes: [
    .font: NSFont.systemFont(ofSize: 10), .foregroundColor: captionColor, .kern: 1.0
])
let slogan = NSAttributedString(string: "窗口随心，布局从容", attributes: [
    .font: chineseFont, .foregroundColor: captionColor, .kern: 3.6
])
let gap: CGFloat = 12
let separatorWidth: CGFloat = 0.5
let captionX = (width - name.size().width - slogan.size().width - gap * 2 - separatorWidth) / 2
let separatorX = captionX + name.size().width + gap
let captionCenterY: CGFloat = 30
name.draw(at: NSPoint(x: captionX, y: captionCenterY - name.size().height / 2))
captionColor.setFill()
NSRect(x: separatorX, y: captionCenterY - 4, width: separatorWidth, height: 8).fill()
slogan.draw(at: NSPoint(x: separatorX + separatorWidth + gap, y: captionCenterY - slogan.size().height / 2))

context.flushGraphics()
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
