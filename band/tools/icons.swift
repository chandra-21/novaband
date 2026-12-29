import AppKit
// Menggambar ikon untuk aplikasi band: swift icons.swift <folder tujuan>
let out = CommandLine.arguments[1]
func save(_ name: String, _ size: Int, _ draw: (CGContext) -> Void) {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(size)); c.scaleBy(x: CGFloat(size) / 100, y: -CGFloat(size) / 100) // y ke bawah, 100 satuan
    c.setLineCap(.round); c.setLineJoin(.round)
    draw(c)
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}
let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1), blue = CGColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
func line(_ c: CGContext, _ w: CGFloat, _ build: (CGMutablePath) -> Void) { let p = CGMutablePath(); build(p); c.setStrokeColor(white); c.setLineWidth(w); c.addPath(p); c.strokePath() }
/// Kepala panah di ujung `at`, menghadap sudut `deg` (0 = atas, searah jarum jam).
func head(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ deg: CGFloat) {
    c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: deg * .pi / 180)
    c.setFillColor(white); c.setStrokeColor(white); c.setLineWidth(6)
    c.move(to: .init(x: 0, y: -20)); c.addLine(to: .init(x: 20, y: 8)); c.addLine(to: .init(x: -20, y: 8)); c.closePath(); c.drawPath(using: .fillStroke); c.restoreGState()
}
save("straight", 58) { c in line(c, 13) { $0.move(to: .init(x: 50, y: 92)); $0.addLine(to: .init(x: 50, y: 36)) }; head(c, 50, 30, 0) }
for (n, s) in [("Left", CGFloat(-1)), ("Right", 1)] {
    save(n.lowercased(), 58) { c in line(c, 13) { $0.move(to: .init(x: 50 - s * 20, y: 92)); $0.addLine(to: .init(x: 50 - s * 20, y: 58)); $0.addQuadCurve(to: .init(x: 50 - s * 2, y: 40), control: .init(x: 50 - s * 20, y: 40)); $0.addLine(to: .init(x: 50 + s * 12, y: 40)) }; head(c, 50 + s * 20, 40, s * 90) }
    save("slight" + n, 58) { c in line(c, 13) { $0.move(to: .init(x: 50 - s * 12, y: 92)); $0.addLine(to: .init(x: 50 - s * 12, y: 64)); $0.addLine(to: .init(x: 50 + s * 12, y: 40)) }; head(c, 50 + s * 18, 33, s * 45) }
}
save("uTurn", 58) { c in line(c, 13) { $0.move(to: .init(x: 72, y: 92)); $0.addLine(to: .init(x: 72, y: 42)); $0.addArc(center: .init(x: 50, y: 42), radius: 22, startAngle: 0, endAngle: .pi, clockwise: true); $0.addLine(to: .init(x: 28, y: 58)) }; head(c, 28, 68, 180) }
save("roundabout", 58) { c in line(c, 12) { $0.addArc(center: .init(x: 50, y: 52), radius: 26, startAngle: .pi * 0.5, endAngle: .pi * 1.75, clockwise: false) }; line(c, 12) { $0.move(to: .init(x: 50, y: 78)); $0.addLine(to: .init(x: 50, y: 95)) }; head(c, 76, 32, 45) }
save("arrive", 58) { c in
    c.setFillColor(CGColor(red: 1, green: 0.27, blue: 0.23, alpha: 1)); c.addArc(center: .init(x: 50, y: 40), radius: 28, startAngle: 0, endAngle: .pi * 2, clockwise: false); c.fillPath()
    c.move(to: .init(x: 26, y: 54)); c.addLine(to: .init(x: 50, y: 94)); c.addLine(to: .init(x: 74, y: 54)); c.closePath(); c.fillPath()
    c.setFillColor(white); c.addArc(center: .init(x: 50, y: 40), radius: 11, startAngle: 0, endAngle: .pi * 2, clockwise: false); c.fillPath()
}
func cursor(_ c: CGContext, _ deg: CGFloat, _ k: CGFloat = 1) {
    c.saveGState(); c.translateBy(x: 50, y: 50); c.rotate(by: deg * .pi / 180); c.scaleBy(x: k, y: k)
    c.move(to: .init(x: 0, y: -40)); c.addLine(to: .init(x: 28, y: 32)); c.addLine(to: .init(x: 0, y: 18)); c.addLine(to: .init(x: -28, y: 32)); c.closePath()
    c.setFillColor(blue); c.setStrokeColor(white); c.setLineWidth(9); c.drawPath(using: .fillStroke); c.restoreGState()
}
for i in 0..<16 { save("marker-\(i)", 48) { cursor($0, CGFloat(i) * 22.5) } }
