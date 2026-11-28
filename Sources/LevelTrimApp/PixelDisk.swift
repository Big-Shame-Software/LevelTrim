import SwiftUI

/// The LevelTrim hero object (a record with a rainbow-striped label) drawn on a 32 × 32 pixel grid.
/// Brand surfaces only: the About window and the empty drop area (styleguide §9).
struct PixelDisk: View {
    var size: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let darkRim = colorScheme == .dark
        return Canvas { context, canvas in
            let unit = canvas.width / 32
            for y in 0..<32 {
                for x in 0..<32 {
                    let dx = Double(x) - 15.5, dy = Double(y) - 15.5
                    let r = (dx * dx + dy * dy).squareRoot()
                    let angle = atan2(-dy, dx)  // 0 = right, π/2 = up
                    let color: Color?
                    if r > 15.5 {
                        color = nil
                    } else if darkRim, r > 14.6 {
                        color = BSSBrand.computerBeige  // keeps the plum record visible on dark surfaces
                    } else if r < 1.5 {
                        color = BSSBrand.cream
                    } else if r < 7.5 {
                        // Four equal label bands, magenta at the top.
                        color = BSSBrand.rainbow[min(3, max(0, (y - 8) * 4 / 16))]
                    } else if r < 8.5 {
                        color = BSSBrand.plumInk
                    } else if r > 11.5, r < 12.6, angle > 2.0, angle < 2.8 {
                        color = BSSBrand.cream  // highlight, top left
                    } else if Int(r) % 2 == 0, r > 9, r < 15 {
                        color = Color(red: 0x4A / 255, green: 0x1E / 255, blue: 0x3B / 255)  // grooves
                    } else {
                        color = BSSBrand.plumInk
                    }
                    if let color {
                        context.fill(Path(CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit, height: unit)),
                                     with: .color(color))
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
