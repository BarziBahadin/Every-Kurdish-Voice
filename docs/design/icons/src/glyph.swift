// Usage: swift glyph.swift "<font PostScript or family name>" "<text>"  -> prints "minX minY maxX maxY\n<svg path d>" (y down)
import CoreText
import Foundation
let font = CTFontCreateWithName(CommandLine.arguments[1] as CFString, 1000, nil)
let s = NSAttributedString(string: CommandLine.arguments[2], attributes: [kCTFontAttributeName as NSAttributedString.Key: font])
let line = CTLineCreateWithAttributedString(s)
let path = CGMutablePath()
for run in CTLineGetGlyphRuns(line) as! [CTRun] {
    let n = CTRunGetGlyphCount(run)
    var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
    CTRunGetGlyphs(run, CFRange(location: 0, length: n), &glyphs)
    CTRunGetPositions(run, CFRange(location: 0, length: n), &pos)
    let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
    for i in 0..<n {
        if let g = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
            let t = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: pos[i].x, ty: -pos[i].y)
            path.addPath(g, transform: t)
        }
    }
}
let b = path.boundingBoxOfPath
print(String(format: "%.1f %.1f %.1f %.1f", b.minX, b.minY, b.maxX, b.maxY))
var d = ""
path.applyWithBlock { e in
    let p = e.pointee.points
    func f(_ q: CGPoint) -> String { String(format: "%.1f %.1f", q.x, q.y) }
    switch e.pointee.type {
    case .moveToPoint: d += "M\(f(p[0]))"
    case .addLineToPoint: d += "L\(f(p[0]))"
    case .addQuadCurveToPoint: d += "Q\(f(p[0])) \(f(p[1]))"
    case .addCurveToPoint: d += "C\(f(p[0])) \(f(p[1])) \(f(p[2]))"
    case .closeSubpath: d += "Z"
    @unknown default: break
    }
}
print(d)
