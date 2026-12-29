import SwiftUI
import CoreLocation

enum BandStyle: String, CaseIterable, Identifiable {
    case combined = "Gabungan", arrow = "Panah", map = "Peta"
    var id: String { rawValue }
}

/// Potret peta gelap yang diambil sesekali; di antaranya hanya digeser dan diputar.
struct MapTile {
    let image: Image
    let size: CGFloat
    let center: CLLocationCoordinate2D
    let heading: Double
    let metersPerPoint: Double
}

struct MiniMapData {
    var position: CLLocationCoordinate2D
    var heading: Double
    var path: [CLLocationCoordinate2D]
    var tile: MapTile?
}

/// Layar jam pada ukuran piksel aslinya.
struct BandScreen: View {
    static let blue = Color(red: 0.25, green: 0.56, blue: 1)

    let frame: BandFrame
    let style: BandStyle
    let map: MiniMapData?
    var now = Date()

    var body: some View {
        ZStack {
            Color.black
            switch style {
            case .combined: combined
            case .arrow: arrowOnly
            case .map: mapFull
            }
        }
        .frame(width: Band.size.width, height: Band.size.height)
        .clipShape(.rect(cornerRadius: Band.corner))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    private var combined: some View {
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                clock.padding(.top, 20)
                arrow(66).frame(height: 78)
                distance(54)
                street(20).frame(height: 50, alignment: .top)
            }
            .frame(maxWidth: .infinity).frame(height: 246, alignment: .top)
            .background(stageColor)
            MiniMap(data: map, anchor: 0.7).frame(height: 190)
            footer.frame(maxHeight: .infinity, alignment: .top).padding(.top, 8)
        }
    }

    private var arrowOnly: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                clock.padding(.top, 20)
                arrow(104).frame(height: 128)
                distance(64)
                Text(frame.maneuver.label).font(.system(size: 24, weight: .semibold))
                Group { if !frame.street.isEmpty { street(22) } }.frame(height: 56, alignment: .top)
            }
            .frame(maxWidth: .infinity).frame(height: 352, alignment: .top)
            .background(stageColor)
            Group {
                if let next = frame.next, let gap = frame.nextGap {
                    HStack(spacing: 8) {
                        Text("Lalu").foregroundStyle(.secondary)
                        Image(systemName: next.symbol).foregroundStyle(Self.blue)
                        Text(Fmt.text(gap))
                    }.font(.system(size: 20, weight: .medium))
                }
            }.frame(height: 48)
            footer
            Spacer(minLength: 0)
        }
    }

    private var mapFull: some View {
        ZStack(alignment: .top) {
            MiniMap(data: map, anchor: 0.68)
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    clock.padding(.top, 18)
                    HStack(spacing: 8) { arrow(36); distance(38) }.frame(height: 52)
                    street(18).lineLimit(1).padding(.bottom, 8)
                }
                .frame(maxWidth: .infinity)
                .background(frame.stage == .now ? Self.blue : Color.black.opacity(0.82))
                Spacer()
                footer.padding(.top, 8).frame(maxWidth: .infinity).frame(height: 82, alignment: .top)
                    .background(Color.black.opacity(0.82))
            }
        }
    }

    private var stageColor: Color { frame.stage == .now ? Self.blue : .black }
    private var accent: Color { frame.stage == .now ? .white : Self.blue }

    private var clock: some View {
        Text(Fmt.clock(now)).font(.system(size: 18, weight: .medium)).monospacedDigit().opacity(0.75)
    }
    private func arrow(_ s: CGFloat) -> some View {
        Image(systemName: frame.maneuver.symbol).font(.system(size: s, weight: .bold)).foregroundStyle(accent)
    }
    private func distance(_ s: CGFloat) -> some View {
        let d = Fmt.distance(frame.distance)
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(d.value).font(.system(size: s, weight: .bold)).monospacedDigit()
            Text(d.unit).font(.system(size: s * 0.45, weight: .semibold))
        }.lineLimit(1).minimumScaleFactor(0.6)
    }
    private func street(_ s: CGFloat) -> some View {
        Text(frame.street.isEmpty ? frame.maneuver.label : Fmt.street(frame.street))
            .font(.system(size: s, weight: .medium)).foregroundStyle(accent)
            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75).padding(.horizontal, 10)
    }
    private var footer: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(Self.blue).frame(width: 140 * min(max(frame.progress, 0.04), 1))
            }.frame(width: 140, height: 6).padding(.vertical, 3)
            Text("Tiba \(Fmt.clock(frame.eta))").font(.system(size: 20, weight: .semibold)).monospacedDigit()
            Text(Fmt.text(frame.remaining)).font(.system(size: 17)).opacity(0.75)
        }
    }
}

/// Peta kecil dengan arah jalan selalu ke atas.
struct MiniMap: View {
    let data: MiniMapData?
    /// Letak penanda posisi, 0 = atas, 1 = bawah.
    let anchor: CGFloat

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.11)))
            guard let data else { return }
            let mpp = data.tile?.metersPerPoint ?? 1.2
            let me = CGPoint(x: size.width / 2, y: size.height * anchor)
            let h = data.heading * .pi / 180

            func place(_ c: CLLocationCoordinate2D) -> CGPoint {
                let o = Geo.offset(c, from: data.position)
                return CGPoint(x: me.x + (o.x * cos(h) - o.y * sin(h)) / mpp,
                               y: me.y - (o.x * sin(h) + o.y * cos(h)) / mpp)
            }
            if let tile = data.tile {
                ctx.drawLayer { l in
                    let c = place(tile.center)
                    l.translateBy(x: c.x, y: c.y)
                    l.rotate(by: .degrees(tile.heading - data.heading))
                    l.draw(tile.image, in: CGRect(x: -tile.size / 2, y: -tile.size / 2, width: tile.size, height: tile.size))
                }
            }
            var path = Path()
            path.addLines(data.path.map(place))
            ctx.stroke(path, with: .color(.white.opacity(0.9)), style: .init(lineWidth: 13, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(BandScreen.blue), style: .init(lineWidth: 9, lineCap: .round, lineJoin: .round))

            var marker = Path()
            marker.addLines([.init(x: me.x, y: me.y - 15), .init(x: me.x + 12, y: me.y + 12),
                             .init(x: me.x, y: me.y + 6), .init(x: me.x - 12, y: me.y + 12)])
            marker.closeSubpath()
            ctx.stroke(marker, with: .color(.black), style: .init(lineWidth: 5, lineJoin: .round))
            ctx.fill(marker, with: .color(.white))
        }
        .clipped()
    }
}

/// Bingkai jam, diperkecil sesuai kebutuhan.
struct WatchShell<Content: View>: View {
    let scale: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Band.corner + 9)
        content
            .frame(width: Band.size.width, height: Band.size.height)
            .clipShape(.rect(cornerRadius: Band.corner))
            .padding(9)
            .background(shape.fill(Color(white: 0.2)))
            .overlay(shape.strokeBorder(Color(white: 0.42), lineWidth: 2))
            .scaleEffect(scale)
            .frame(width: (Band.size.width + 18) * scale, height: (Band.size.height + 18) * scale)
    }
}

struct BandMockup: View {
    let screen: BandScreen
    let scale: CGFloat

    var body: some View {
        WatchShell(scale: scale) { screen }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pratinjau layar jam: \(screen.frame.maneuver.label), \(Fmt.text(screen.frame.distance))")
    }
}
