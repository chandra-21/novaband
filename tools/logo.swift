import AppKit
// Logo Novaband: denyut yang menjadi panah navigasi.
// swift tools/logo.swift <ikon iPhone 1024> <ikon band 144>
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func col(_ h: Int, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
func grad(_ c: [CGColor], _ l: [CGFloat]) -> CGGradient { CGGradient(colorsSpace: rgb, colors: c as CFArray, locations: l)! }

func art(_ size: Int, round: Bool) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                      bitmapInfo: (round ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    let k = CGFloat(size) / 1024
    c.translateBy(x: 0, y: CGFloat(size)); c.scaleBy(x: k, y: -k)
    if round { c.addEllipse(in: CGRect(x: 6, y: 6, width: 1012, height: 1012)); c.clip() }
    c.drawLinearGradient(grad([col(0x0B1430), col(0x03050D)], [0, 1]), start: .init(x: 512, y: 0), end: .init(x: 512, y: 1024), options: [])
    // Cahaya nova di belakang panah.
    c.drawRadialGradient(grad([col(0x19E3C2, 0.42), col(0x1D6BFF, 0.16), col(0x1D6BFF, 0)], [0, 0.45, 1]),
                         startCenter: .init(x: 770, y: 350), startRadius: 0, endCenter: .init(x: 770, y: 350), endRadius: 560, options: [])

    // Pada ikon band yang kecil, gambarnya dibuat sedikit lebih kecil supaya muat di lingkaran.
    if round { c.translateBy(x: 512, y: 512); c.scaleBy(x: 0.84, y: 0.84); c.translateBy(x: -512, y: -512) }
    let line = CGMutablePath()
    line.move(to: .init(x: 128, y: 610)); line.addLine(to: .init(x: 262, y: 610))
    line.addLine(to: .init(x: 350, y: 408)); line.addLine(to: .init(x: 474, y: 800)); line.addLine(to: .init(x: 648, y: 432))
    // Kepala panah, menghadap searah garis terakhir.
    let a = atan2(648.0 - 474, 800.0 - 432)
    let t = CGAffineTransform(translationX: 700, y: 322).rotated(by: a)
    let head = CGMutablePath()
    head.move(to: .init(x: 0, y: -170), transform: t); head.addLine(to: .init(x: 150, y: 170), transform: t)
    head.addLine(to: .init(x: 0, y: 96), transform: t); head.addLine(to: .init(x: -150, y: 170), transform: t); head.closeSubpath()
    let w: CGFloat = round ? 82 : 62
    var place = CGAffineTransform(translationX: 66, y: 22)
    let shape = line.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 4).normalized()
        .union(head.copy(strokingWithWidth: 44, lineCap: .round, lineJoin: .round, miterLimit: 4).normalized())
        .union(head).copy(using: &place)!

    for (blur, alpha) in [(110.0, 0.55), (42.0, 0.6)] {
        c.saveGState(); c.setShadow(offset: .zero, blur: blur * k, color: col(0x1FB8FF, alpha)); c.setFillColor(col(0x1FA8FF)); c.addPath(shape); c.fillPath(); c.restoreGState()
    }
    c.saveGState(); c.addPath(shape); c.clip()
    c.drawLinearGradient(grad([col(0x2457FF), col(0x18A8FF), col(0x1FF0C4), col(0xD6FFF4)], [0, 0.42, 0.78, 1]),
                         start: .init(x: 120, y: 760), end: .init(x: 800, y: 190), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()
    return c.makeImage()!
}
func save(_ i: CGImage, _ p: String) { try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: p)) }
save(art(1024, round: false), CommandLine.arguments[1])
save(art(144, round: true), CommandLine.arguments[2])
