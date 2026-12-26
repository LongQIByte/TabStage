// Sunset Arpeggio (Original TabStage Demo) — music and score artwork: CC0 1.0.
// Run from the repository root with: swift scripts/generate_demo_score.swift
import AppKit
import ImageIO
import UniformTypeIdentifiers

// Guitar strings run from low E to high e in these open chord shapes.
enum Chord: String {
    case Em, C, G, D

    var frets: [Int] {
        switch self {
        case .Em: [0, 2, 2, 0, 0, 0]
        case .C:  [-1, 3, 2, 0, 1, 0]
        case .G:  [3, 2, 0, 0, 0, 3]
        case .D:  [-1, -1, 0, 2, 3, 2]
        }
    }
    var bass: Int { 6 - frets.firstIndex(where: { $0 >= 0 })! }
}

// Each digit is one eighth note: 1 = high e, 0 = the chord's bass.
// The second and third sections add pinches and a moving treble voice.
struct Bar {
    let chord: Chord
    let strings: [Int]
    let pinch: Bool
    let changes: [Int: Int] // eighth-note index to replacement fret

    init(_ chord: Chord, _ pattern: String, pinch: Bool = false, changes: [Int: Int] = [:]) {
        self.chord = chord
        self.strings = pattern.map { $0.wholeNumberValue! }
        self.pinch = pinch
        self.changes = changes
        precondition(strings.count == 8 && strings.first == 0)
    }
}

let sections: [[Bar]] = [
    [
        Bar(.Em, "03213212"), Bar(.C, "03212312"), Bar(.G, "04312321"),
        Bar(.D, "03213232"), Bar(.Em, "04231232"), Bar(.C, "03212321"),
        Bar(.D, "02312312"), Bar(.G, "04321232"), Bar(.C, "03213212"),
        Bar(.Em, "04231232"), Bar(.C, "03212321"), Bar(.D, "02313232")
    ], [
        Bar(.G, "04231323", pinch: true), Bar(.D, "03213212", changes: [3: 3]),
        Bar(.Em, "04231213", changes: [4: 2]), Bar(.C, "03213232", pinch: true),
        Bar(.G, "04312123", changes: [5: 2]), Bar(.D, "03213212", changes: [6: 0]),
        Bar(.C, "04231232", pinch: true), Bar(.Em, "03212312", changes: [3: 3, 6: 2]),
        Bar(.D, "03212321", changes: [7: 0]), Bar(.C, "03231232", pinch: true),
        Bar(.G, "04321231", changes: [7: 2]), Bar(.D, "03213212", changes: [3: 0])
    ], [
        Bar(.Em, "03213212", pinch: true), Bar(.C, "03212312", changes: [6: 3]),
        Bar(.G, "04312321", changes: [7: 2]), Bar(.D, "03213232", changes: [3: 0]),
        Bar(.C, "04231232", pinch: true), Bar(.Em, "03212321", changes: [7: 3]),
        Bar(.G, "04321231", changes: [4: 2]), Bar(.D, "03213212", changes: [6: 0]),
        Bar(.Em, "04231232", pinch: true), Bar(.C, "03212321", changes: [7: 3]),
        Bar(.D, "03213212", changes: [3: 3]), Bar(.G, "04321321", pinch: true)
    ]
]
let sectionNames = ["A    /    Golden hour", "B    /    Long shadows", "C    /    Afterglow"]
let directions = ["Even eighth notes", "Bring out the high notes", "Slow down in the final two bars"]
let ink = NSColor(srgbRed: 0.07, green: 0.15, blue: 0.19, alpha: 1)
let muted = NSColor(srgbRed: 0.31, green: 0.40, blue: 0.43, alpha: 1)
let teal = NSColor(srgbRed: 0.0, green: 0.41, blue: 0.39, alpha: 1)
let coral = NSColor(srgbRed: 0.94, green: 0.38, blue: 0.18, alpha: 1)
let rule = NSColor(srgbRed: 0.74, green: 0.81, blue: 0.81, alpha: 1)

func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor = ink,
           weight: NSFont.Weight = .regular, align: CGFloat = 0, serif: Bool = false) {
    let font = serif ? NSFont(name: "Georgia-Bold", size: size)! :
        .monospacedDigitSystemFont(ofSize: size, weight: weight)
    let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
    let bounds = string.size()
    string.draw(at: CGPoint(x: x - align * bounds.width, y: y - bounds.height / 2))
}

func line(_ x: CGFloat, _ y: CGFloat, _ endX: CGFloat, _ endY: CGFloat,
          _ color: NSColor, _ width: CGFloat = 1) {
    let path = NSBezierPath()
    path.move(to: CGPoint(x: x, y: y))
    path.line(to: CGPoint(x: endX, y: endY))
    path.lineWidth = width
    color.setStroke()
    path.stroke()
}

func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)).fill()
}

func diagram(_ chord: Chord, x: CGFloat, y: CGFloat) {
    label(chord.rawValue, x + 40, y - 42, 24, teal, weight: .bold, align: 0.5)
    for fret in 0...4 {
        let v = y + CGFloat(fret) * 17
        line(x, v, x + 80, v, muted, fret == 0 ? 4 : 1.2)
    }
    for (i, fret) in chord.frets.enumerated() {
        let u = x + CGFloat(i) * 16
        line(u, y, u, y + 68, muted, 1.2)
        if fret > 0 {
            dot(u, y + (CGFloat(fret) - 0.5) * 17, 6.6, teal)
        } else {
            label(fret == 0 ? "○" : "×", u, y - 13, 16, ink, weight: .medium, align: 0.5)
        }
    }
}

func system(_ page: Int, row: Int, y: CGFloat) {
    let start: CGFloat = 82, measure: CGFloat = 288
    for (i, text) in ["e", "B", "G", "D", "A", "E"].enumerated() {
        let v = y + CGFloat(i) * 20
        label(text, 59, v, 15, muted, weight: .medium, align: 0.5)
        line(start, v, start + measure * 3, v, muted, 1.3)
    }
    for i in 0...3 {
        let u = start + measure * CGFloat(i)
        line(u, y, u, y + 100, ink, 1.8)
    }

    for column in 0..<3 {
        let n = row * 3 + column
        let bar = sections[page][n]
        let x = start + measure * CGFloat(column)
        let first = x + 25
        let step: CGFloat = 34
        label(String(format: "%02d", page * 12 + n + 1), x, y - 34, 16, muted, weight: .medium)
        label(bar.chord.rawValue, x + 36, y - 36, 28, teal, weight: .bold)

        func note(_ string: Int, at u: CGFloat, fret: Int? = nil) {
            let v = y + CGFloat(string - 1) * 20
            let value = fret ?? bar.chord.frets[6 - string]
            precondition(value >= 0)
            NSColor.white.setFill()
            NSRect(x: u - 9, y: v - 9, width: 18, height: 18).fill()
            label(String(value), u, v, 21, ink, weight: .bold, align: 0.5)
        }

        if bar.pinch { note(1, at: first) }
        for (beat, string) in bar.strings.enumerated() {
            let u = first + CGFloat(beat) * step
            note(string == 0 ? bar.chord.bass : string, at: u, fret: bar.changes[beat])
            line(u, y + 120, u, y + 140, muted, 1.7)
            if beat.isMultiple(of: 2) { line(u - 0.8, y + 140, u + step + 0.8, y + 140, muted, 5) }
        }
    }
    if page == 2 && row == 3 { line(953, y, 953, y + 100, ink, 5) }
}

func drawPage(_ page: Int) {
    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: 1000, height: 1414).fill()

    // Setting sun and a reflection drawn entirely from paths.
    dot(86, 87, 31, coral)
    NSColor.white.setFill()
    NSRect(x: 54, y: 88, width: 64, height: 32).fill()
    for i in 0..<3 {
        let dx = CGFloat(i) * 9, v = 94 + CGFloat(i) * 9
        line(50 + dx, v, 122 - dx, v, teal, 5)
    }
    label("Sunset Arpeggio", 148, 74, 49, serif: true)
    label("(Original TabStage Demo)", 151, 120, 20, muted, weight: .medium)
    label("GUITAR   /   TAB", 948, 66, 16, teal, weight: .bold, align: 1)
    label("0\(page + 1)   /   03", 948, 110, 32, ink, weight: .semibold, align: 1)
    line(52, 155, 948, 155, ink, 2)

    label("1=G · 4/4", 52, 205, 29, weight: .bold)
    label("76 BPM   ·   Fingerstyle", 52, 250, 21, weight: .medium)
    label("Standard tuning   E A D G B e", 52, 289, 19, muted)
    for (n, chord) in [Chord.Em, .C, .G, .D].enumerated() {
        diagram(chord, x: 425 + 142 * CGFloat(n), y: 233)
    }

    line(52, 330, 948, 330, rule, 1.5)
    label(sectionNames[page], 52, 363, 21, teal, weight: .bold)
    label(directions[page], 948, 363, 19, muted, align: 1)
    for row in 0..<4 { system(page, row: row, y: 450 + CGFloat(row) * 231) }
    line(52, 1327, 948, 1327, rule, 1.5)
    label("TabStage", 52, 1361, 19, teal, weight: .bold)
    label("CC0 Public Domain", 500, 1361, 17, muted, weight: .medium, align: 0.5)
    label("Page \(page + 1) / 3", 948, 1361, 18, ink, weight: .semibold, align: 1)
}

let folder = URL(fileURLWithPath: "Samples/Demo-Sunset-Arpeggio-G", isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for page in sections.indices {
    precondition(sections[page].count == 12)
    let bitmap = CGContext(data: nil, width: 2000, height: 2828, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    bitmap.translateBy(x: 0, y: CGFloat(bitmap.height))
    bitmap.scaleBy(x: 2, y: -2)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: true)
    drawPage(page)
    NSGraphicsContext.restoreGraphicsState()
    let url = folder.appending(path: "0\(page + 1).png")
    let output = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(output, bitmap.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(output))
}
