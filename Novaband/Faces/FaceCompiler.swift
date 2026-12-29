import CoreGraphics
import CryptoKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Membuat berkas wajah jam untuk Band 10. Format mengikuti catatan band10-toolkit dan vela-band-facekit (MIT, lihat THIRD_PARTY_NOTICES.md).
enum FaceCompiler {
    enum Failure: LocalizedError {
        case render
        var errorDescription: String? { "Gambar wajah jam gagal dibuat." }
    }

    struct Pixels: Sendable { let w: Int, h: Int; var rgba: [UInt8] }

    // MARK: Susunan berkas

    private enum Item: Sendable {
        case image(Int)
        case number([UInt8], list: Int, digits: Int, pad: Bool, side: Int, gap: Int)
        case choice([UInt8], list: Int, values: [Int])
        case script(Int)
    }
    private struct Part: Sendable {
        var items: [(item: Item, x: Int, y: Int)] = []
        var images: [Pixels] = []
        var lists: [[Pixels]] = []
        var files: [(name: String, data: Data)] = []
    }

    @MainActor static func build(layers: [Layer], sleeping: [Layer], preview: some View, id: String, name: String) async throws -> Data {
        let main = layers.contains(where: \.needsScript) ? try await script(layers) : try await native(layers)
        let aod = try await native(sleeping)
        let shot = try pixels(preview, Band.size)
        return await Task.detached(priority: .userInitiated) { pack([main, aod], preview: shot, id: id, name: name) }.value
    }

    // MARK: Gambar

    @MainActor private static func pixels(_ v: some View, _ size: CGSize) throws -> Pixels {
        let r = ImageRenderer(content: v.frame(width: size.width, height: size.height).environment(\.colorScheme, .dark))
        r.scale = 1
        r.proposedSize = .init(size)
        let w = Int(size.width), h = Int(size.height)
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        guard let cg = r.cgImage, let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw Failure.render }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: buf.count, by: 4) {
            let a = Int(buf[i + 3])
            if a == 0 { buf[i] = 0; buf[i + 1] = 0; buf[i + 2] = 0 }
            else if a < 255 { for c in 0..<3 { buf[i + c] = UInt8(min(255, (Int(buf[i + c]) * 255 + a / 2) / a)) } }
        }
        return Pixels(w: w, h: h, rgba: buf)
    }

    /// Gambar diam yang berurutan digabung jadi satu.
    private static func merged(_ layers: [Layer]) -> [Layer] {
        var out: [Layer] = [], art: [AnyView] = []
        func flush() {
            guard !art.isEmpty else { return }
            let views = art
            out.append(Layer(kind: .art(AnyView(ZStack { ForEach(views.indices, id: \.self) { views[$0].frame(width: Band.size.width, height: Band.size.height) } }))))
            art = []
        }
        // Angka dan gambar berubah selalu di atas gambar diam, jadi semua gambar diam sebelum jarum boleh digabung.
        for l in layers {
            if case .art(let v) = l.kind { art.append(v) }
        }
        flush()
        out += layers.filter { if case .art = $0.kind { false } else { true } }
        return out
    }

    private static let digits = "0123456789-"

    @MainActor private static func native(_ layers: [Layer]) async throws -> Part {
        var p = Part()
        for l in merged(layers) {
            let at = (Int(l.x), Int(l.y))
            switch l.kind {
            case .art(let v):
                p.items.append((.image(p.images.count), 0, 0))
                p.images.append(try pixels(v, Band.size))
            case .number(let s, let look, let n, let pad, let side):
                p.items.append((.number(s.native ?? [], list: p.lists.count, digits: n, pad: pad, side: side.rawValue, gap: look.gap), at.0, at.1))
                p.lists.append(try digits.map { try pixels(Glyphs(text: String($0), look: look, box: look.cell), look.cell) })
            case .list(let s, let items, let size):
                p.items.append((.choice(s.native ?? [], list: p.lists.count, values: items.map(\.value)), at.0, at.1))
                p.lists.append(try items.map { try pixels($0.view, size) })
            case .gauge, .hand: break
            }
            await Task.yield()
        }
        return p
    }

    // MARK: Wajah dengan skrip (jarum, cincin, tidur, oksigen)

    @MainActor private static func script(_ layers: [Layer]) async throws -> Part {
        var files: [(name: String, data: Data)] = [], rows: [String] = []
        func add(_ name: String, _ p: Pixels) throws { files.append(("lua/\(name).png", try png(p))) }
        for (i, l) in merged(layers).enumerated() {
            let k = "i\(i)_", x = Int(l.x), y = Int(l.y)
            switch l.kind {
            case .art(let v):
                try add(k + "0", try pixels(v, Band.size))
                rows.append("{t='a',s='\(k)',x=0,y=0}")
            case .number(let s, let look, let n, let pad, let side):
                for (j, c) in digits.enumerated() { try add(k + "\(j)", try pixels(Glyphs(text: String(c), look: look, box: look.cell), look.cell)) }
                rows.append("{t='n',s='\(k)',k='\(s.script)',x=\(x),y=\(y),w=\(Int(look.cell.width)),g=\(look.gap),n=\(n),p=\(pad),a=\(side.rawValue)}")
            case .list(let s, let items, let size):
                for (j, it) in items.enumerated() { try add(k + "\(j)", try pixels(it.view, size)) }
                rows.append("{t='l',s='\(k)',k='\(s.script)',x=\(x),y=\(y),v={\(items.map { String($0.value) }.joined(separator: ","))}}")
            case .gauge(let s, let lo, let hi, let n, let size, let make):
                for j in 0...n { try add(k + "\(j)", try pixels(make(Double(j) / Double(n)), size)); if j % 8 == 0 { await Task.yield() } }
                rows.append("{t='g',s='\(k)',k='\(s.script)',x=\(x),y=\(y),lo=\(lo),hi=\(hi),n=\(n)}")
            case .hand(let h, let size, let v):
                // Tiap posisi dipotong seukuran jarumnya supaya ringan di jam.
                var pos: [String] = []
                for j in 0..<60 {
                    let (cut, dx, dy) = cropped(try pixels(v.frame(width: size, height: size).rotationEffect(.degrees(Double(j) * 6)), .init(width: size, height: size)))
                    try add(k + "\(j)", cut)
                    pos.append("{\(x + dx),\(y + dy)}")
                    if j % 8 == 0 { await Task.yield() }
                }
                rows.append("{t='h',s='\(k)',k='\(h.rawValue)',p={\(pos.joined(separator: ","))}}")
            }
            await Task.yield()
        }
        files.append(("lua/main.lua", Data(runtime.replacingOccurrences(of: "--ROWS--", with: rows.joined(separator: ",\n")).utf8)))
        files.sort { $0.name < $1.name }
        var p = Part()
        p.items = [(.script(files.firstIndex { $0.name == "lua/main.lua" }!), 0, 0)]
        p.files = files
        return p
    }

    private static func cropped(_ p: Pixels) -> (Pixels, Int, Int) {
        var x0 = p.w, x1 = -1, y0 = p.h, y1 = -1
        for y in 0..<p.h { for x in 0..<p.w where p.rgba[(y * p.w + x) * 4 + 3] > 0 {
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        } }
        guard x1 >= x0 else { return (p, 0, 0) }
        var out: [UInt8] = []
        for y in y0...y1 { out += p.rgba[((y * p.w + x0) * 4)..<((y * p.w + x1 + 1) * 4)] }
        return (Pixels(w: x1 - x0 + 1, h: y1 - y0 + 1, rgba: out), x0, y0)
    }

    private static func png(_ p: Pixels) throws -> Data {
        let out = NSMutableData()
        guard let provider = CGDataProvider(data: Data(p.rgba) as CFData),
              let cg = CGImage(width: p.w, height: p.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let dst = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { throw Failure.render }
        CGImageDestinationAddImage(dst, cg, nil)
        guard CGImageDestinationFinalize(dst) else { throw Failure.render }
        return out as Data
    }

    private static let runtime = """
    local lvgl = require("lvgl")
    local okd, dataman = pcall(require, "dataman")
    local DIR = SCRIPT_PATH or "/"
    local L = {
    --ROWS--
    }
    local TL, HIDDEN = lvgl.ALIGN.TOP_LEFT, lvgl.FLAG.HIDDEN
    local V, awake, uses = {}, true, {}
    local root = lvgl.Object(nil, { w = 212, h = 520, bg_color = 0x000000, bg_opa = lvgl.OPA(100), border_width = 0, pad_all = 0 })
    root:clear_flag(lvgl.FLAG.SCROLLABLE)
    root:clear_flag(lvgl.FLAG.CLICKABLE)
    root:add_flag(lvgl.FLAG.EVENT_BUBBLE)

    local function image(file, x, y)
      local o = lvgl.Image(root, { src = DIR .. file .. ".png", align = { type = TL, x_ofs = x, y_ofs = y } })
      o:clear_flag(lvgl.FLAG.CLICKABLE)
      o:add_flag(lvgl.FLAG.EVENT_BUBBLE)
      return { o = o, f = file, x = x, y = y, on = true }
    end
    local function change(i, file, x, y)
      if i.f ~= file then i.f = file; i.o:set({ src = DIR .. file .. ".png" }) end
      if i.x ~= x or i.y ~= y then i.x = x; i.y = y; i.o:set({ align = { type = TL, x_ofs = x, y_ofs = y } }) end
      if not i.on then i.on = true; i.o:clear_flag(HIDDEN) end
    end
    local function hide(i)
      if i.on then i.on = false; i.o:add_flag(HIDDEN) end
    end

    local function digits(l)
      local v, t = V[l.k], {}
      if v == nil then t = { 10, 10 } else
        local s = tostring(math.floor(v))
        while l.p and #s < l.n do s = "0" .. s end
        s = s:sub(-l.n)
        for c in s:gmatch("%d") do t[#t + 1] = tonumber(c) end
      end
      local w = #t * l.w + (#t - 1) * l.g
      local x = l.x
      if l.a == 2 then x = l.x - w // 2 elseif l.a == 0 then x = l.x - w end
      for i = 1, #l.o do
        if t[i] then change(l.o[i], l.s .. t[i], x + (i - 1) * (l.w + l.g), l.y) else hide(l.o[i]) end
      end
    end
    local function draw(l)
      if l.t == "n" then digits(l)
      elseif l.t == "l" then
        local v, best = V[l.k], 1
        if v == nil then return end
        for i = 1, #l.v do if l.v[i] <= v then best = i end end
        change(l.o[1], l.s .. (best - 1), l.x, l.y)
      elseif l.t == "g" then
        local f = ((V[l.k] or l.lo) - l.lo) / (l.hi - l.lo)
        if f < 0 then f = 0 elseif f > 1 then f = 1 end
        change(l.o[1], l.s .. math.floor(f * l.n + 0.5), l.x, l.y)
      elseif l.t == "h" then
        local i
        if l.k == "h" then i = ((V.timeHour or 10) % 12) * 5 + (V.timeMinute or 0) // 12
        elseif l.k == "m" then i = V.timeMinute or 0
        else i = V.timeSecond or 0 end
        i = math.floor(i) % 60
        change(l.o[1], l.s .. i, l.p[i + 1][1], l.p[i + 1][2])
      end
    end
    local function want(k, l)
      uses[k] = uses[k] or {}
      table.insert(uses[k], l)
    end
    for _, l in ipairs(L) do
      l.o = {}
      if l.t == "a" then l.o[1] = image(l.s .. "0", 0, 0)
      elseif l.t == "n" then
        for i = 1, math.max(l.n, 2) do l.o[i] = image(l.s .. "0", l.x, l.y); hide(l.o[i]) end
        want(l.k, l)
      elseif l.t == "h" then
        l.o[1] = image(l.s .. "0", l.p[1][1], l.p[1][2])
        if l.k == "h" then want("timeHour", l); want("timeMinute", l)
        elseif l.k == "m" then want("timeMinute", l) else want("timeSecond", l) end
      else
        l.o[1] = image(l.s .. "0", l.x, l.y)
        want(l.k, l)
      end
    end
    local function refresh(k)
      if awake then for _, l in ipairs(uses[k] or {}) do pcall(draw, l) end end
    end
    local function all()
      for _, l in ipairs(L) do pcall(draw, l) end
    end

    local function listen(k, fn)
      local function got(raw)
        if type(raw) ~= "number" or raw < 0 or raw >= 0x7FFF0000 then fn(nil) else fn(raw / 256) end
      end
      pcall(dataman.subscribe, k, root, function(_, raw) pcall(got, raw) end)
      if type(dataman.get) == "function" then
        local ok, raw = pcall(dataman.get, k)
        if ok and raw ~= nil then pcall(got, raw) end
      end
    end
    local sh, sm
    local function sleep()
      local total
      if sh then
        if sh > 24 then total = sh
        elseif sh == math.floor(sh) then total = sh * 60 + (sm or 0)
        else total = sh * 60 end
      end
      if total == nil or total <= 0 then V.sleepH, V.sleepM, V.sleepP = nil, nil, nil
      else
        total = math.floor(total + 0.5)
        V.sleepH, V.sleepM, V.sleepP = total // 60, total % 60, total / 4.8
      end
      refresh("sleepH"); refresh("sleepM"); refresh("sleepP")
    end
    if okd and dataman then
      for k in pairs(uses) do
        if k:sub(1, 5) ~= "sleep" then
          listen(k, function(v)
            if v and k ~= "healthStepProgress" and k ~= "healthCalorieProgress" then v = math.floor(v) end
            if (k == "healthHeartRate" or k == "healthOxygenSpO2") and v == 0 then v = nil end
            V[k] = v
            refresh(k)
          end)
        end
      end
      if uses.sleepH or uses.sleepM or uses.sleepP then
        listen("healthSleepDuration", function(v) sh = v; sleep() end)
        listen("healthSleepDurationMinute", function(v) sm = v; sleep() end)
      end
    end
    all()

    function pageOnResume() awake = true; all() end
    function pageOnPause() awake = false end
    function ScreenStateChangedCB(pre, now, _)
      if now == "ON" then pageOnResume() elseif pre == "ON" then pageOnPause() end
    end
    """

    // MARK: Biner

    private static func pack(_ parts: [Part], preview: Pixels, id: String, name: String) -> Data {
        let headers = 0xA8 + parts.count * 0x58
        var body = Data(), faces: [Data] = []
        var previewAt = 0

        for (n, p) in parts.enumerated() {
            // Properti dulu, supaya ukuran tabelnya diketahui.
            var props: [Data] = [], widgetProps: [Data] = []
            for e in p.items {
                var ref: UInt32
                switch e.item {
                case .image(let i): ref = 0x0200_0000 | UInt32(i)
                case .script(let i): ref = 0x0500_0000 | UInt32(i)
                case .number(let src, let list, let digits, let pad, let side, let gap):
                    ref = 0x0700_0000 | UInt32(widgetProps.count)
                    var w = Data(count: 20)
                    w[0] = src[0]; w[1] = src[1]
                    w[2] = UInt8(digits)
                    w[3] = 0x10 | (pad ? 4 : 0) | UInt8(side)
                    w[8] = UInt8(list & 0xFF); w[9] = UInt8(list >> 8); w[11] = 3
                    w[13] = UInt8(truncatingIfNeeded: gap)
                    widgetProps.append(w)
                case .choice(let src, let list, let values):
                    ref = 0x0700_0000 | UInt32(widgetProps.count)
                    var w = Data(count: 16 + values.count * 4)
                    w[0] = src[0]; w[1] = src[1]; w[3] = 0x20
                    w[8] = UInt8(list & 0xFF); w[9] = UInt8(list >> 8); w[11] = 3
                    w[13] = 2
                    for (i, v) in values.enumerated() { w[16 + i * 4] = UInt8(v & 0xFF); w[17 + i * 4] = UInt8(v >> 8) }
                    widgetProps.append(w)
                }
                var d = Data()
                d.le32(ref); d.le16(e.x); d.le16(e.y); d.append(Data(count: 8))
                props.append(d)
            }
            let images = p.images.map(block), lists = p.lists.map(block)
            let files = p.files.map { f -> Data in
                var d = Data()
                d.le32(UInt32(f.name.utf8.count) << 24 | UInt32(f.data.count)); d.append(Data(count: 16)); d.append(Data(f.name.utf8)); d.append(f.data)
                return d
            }
            let sections: [(type: UInt8, rows: [Data])] = [(0, props), (1, []), (2, images), (3, lists), (4, []), (5, files), (6, []), (7, widgetProps), (8, []), (9, [])]

            let start = headers + body.count
            var table = Data(), content = Data()
            let tableSize = sections.reduce(0) { $0 + $1.rows.count * 16 }
            var head = Data()
            var rowAt = start
            // Properti kecil langsung setelah tabel, lalu pratinjau (wajah pertama), lalu gambar.
            var offsets: [UInt8: [Int]] = [:]
            func place(_ type: UInt8, _ rows: [Data]) {
                offsets[type] = rows.map { r in
                    let at = start + tableSize + content.count
                    content.append(r); content.append(Data(count: (4 - r.count % 4) % 4))
                    return at
                }
            }
            place(0, props); place(7, widgetProps)
            if n == 0 { previewAt = start + tableSize + content.count; let b = block(preview); content.append(b); content.append(Data(count: (4 - b.count % 4) % 4)) }
            place(2, images); place(3, lists); place(5, files)
            head.le32(0); head.le32(n == 0 ? UInt32(previewAt) : 0)
            for s in sections {
                head.le32(UInt32(s.rows.count)); head.le32(UInt32(rowAt))
                for (i, r) in s.rows.enumerated() {
                    table.le32(UInt32(s.type) << 24 | UInt32(i)); table.le32(0); table.le32(UInt32(offsets[s.type]![i])); table.le32(UInt32(r.count))
                }
                rowAt += s.rows.count * 16
            }
            faces.append(head)
            body.append(table); body.append(content)
        }

        var out = Data(count: 0xA8)
        out.replaceSubrange(0..<4, with: [0x5A, 0xA5, 0x34, 0x12])
        out[0x11] = 0x08
        out[0x1C] = UInt8(parts.count)
        out[0x1E] = parts.count > 1 ? 4 : 1
        var at = Data(); at.le32(UInt32(previewAt))
        out.replaceSubrange(0x20..<0x24, with: at)
        out.replaceSubrange(0x28..<(0x28 + id.utf8.count), with: Data(id.utf8))
        let title = Data(name.utf8.prefix(59))
        out.replaceSubrange(0x68..<(0x68 + title.count), with: title)
        for f in faces { out.append(f) }
        out.append(body)
        return out
    }

    private static func block(_ p: Pixels) -> Data {
        let load = compressed(p)
        var d = Data([0x10, 4, 0, 0])
        d.le16(p.w); d.le16(p.h); d.le32(UInt32(load.count)); d.append(load)
        return d
    }
    private static func block(_ list: [Pixels]) -> Data {
        let loads = list.map(compressed)
        var d = Data([0x10, UInt8(list.count), 4, 0])
        d.le16(list[0].w); d.le16(list[0].h)
        d.le32(UInt32(loads.reduce(loads.count * 4) { $0 + $1.count }))
        for l in loads { d.le32(UInt32(l.count)) }
        for l in loads { d.append(l) }
        return d
    }

    /// Palet 256 warna (BGRA) + indeks, dimampatkan RLE.
    private static func compressed(_ p: Pixels) -> Data {
        let (palette, index) = quantized(p)
        var raw = [UInt8]()
        raw.reserveCapacity(1024 + index.count)
        for i in 0..<256 {
            let c = i < palette.count ? palette[i] : 0
            raw += [UInt8(c >> 8 & 0xFF), UInt8(c >> 16 & 0xFF), UInt8(c >> 24), UInt8(c & 0xFF)]
        }
        raw += index
        var out: [UInt8] = []
        var i = 0
        let n = raw.count
        func run(_ at: Int, _ limit: Int) -> Int {
            var k = 1
            while k < limit, at + k < n, raw[at + k] == raw[at] { k += 1 }
            return k
        }
        while i < n {
            let r = run(i, 127)
            if r >= 3 { out.append(UInt8(r)); out.append(raw[i]); i += r; continue }
            let start = i
            i += r
            while i < n, i - start < 127 {
                let k = run(i, 3)
                if k >= 3 { break }
                i += min(k, 127 - (i - start))
            }
            out.append(0x80 | UInt8(i - start)); out += raw[start..<i]
        }
        var d = Data([0xE0, 0x21, 0xA5, 0x5A])
        d.le32(UInt32(n) << 4 | 1)
        d.append(contentsOf: out)
        return d
    }

    /// Warna disimpan sebagai RGBA 32 bit.
    private static func quantized(_ p: Pixels) -> ([UInt32], [UInt8]) {
        let n = p.w * p.h
        var px = [UInt32](repeating: 0, count: n)
        var exact: [UInt32: UInt8] = [:], list: [UInt32] = [], over = false, opaque = true
        for i in 0..<n {
            let a = p.rgba[i * 4 + 3]
            let c = UInt32(p.rgba[i * 4]) << 24 | UInt32(p.rgba[i * 4 + 1]) << 16 | UInt32(p.rgba[i * 4 + 2]) << 8 | UInt32(a)
            px[i] = c
            if a < 255 { opaque = false }
            if !over, exact[c] == nil {
                if list.count == 256 { over = true } else { exact[c] = UInt8(list.count); list.append(c) }
            }
        }
        if !over { return (list, px.map { exact[$0]! }) }

        func ch(_ c: UInt32, _ k: Int) -> Int { Int(c >> UInt32(24 - k * 8) & 0xFF) }
        // Median cut pada warna yang sudah disederhanakan.
        var hist: [UInt32: Int] = [:]
        for c in px { hist[c & 0xF8FC_F8F0 | (c & 0xFF == 255 ? 0xFF : 0), default: 0] += 1 }
        struct Box { var colors: [(UInt32, Int)]; var axis = 0; var span = 0; var score = 0 }
        func measured(_ colors: [(UInt32, Int)]) -> Box {
            var b = Box(colors: colors)
            for k in 0..<4 {
                var lo = 255, hi = 0
                for c in colors { let v = ch(c.0, k); lo = min(lo, v); hi = max(hi, v) }
                if hi - lo > b.span { b.span = hi - lo; b.axis = k }
            }
            b.score = b.span * Int(Double(colors.reduce(0) { $0 + $1.1 }).squareRoot() * 16)
            return b
        }
        var boxes = [measured(hist.map { ($0.key, $0.value) })]
        while boxes.count < 256, let i = boxes.indices.max(by: { boxes[$0].score < boxes[$1].score }), boxes[i].span > 0 {
            let b = boxes[i], sorted = b.colors.sorted { ch($0.0, b.axis) < ch($1.0, b.axis) }
            let half = sorted.reduce(0) { $0 + $1.1 } / 2
            var sum = 0, cut = 0
            while cut < sorted.count - 1 { sum += sorted[cut].1; cut += 1; if sum >= half { break } }
            boxes[i] = measured(Array(sorted[..<cut])); boxes.append(measured(Array(sorted[cut...])))
        }
        let palette = boxes.map { b -> UInt32 in
            var s = [0, 0, 0, 0], t = 0
            for c in b.colors { for k in 0..<4 { s[k] += ch(c.0, k) * c.1 }; t += c.1 }
            return UInt32(s[0] / t) << 24 | UInt32(s[1] / t) << 16 | UInt32(s[2] / t) << 8 | UInt32(s[3] / t)
        }
        let table = palette.map { c in (ch(c, 0), ch(c, 1), ch(c, 2), ch(c, 3)) }
        var cache: [UInt32: UInt8] = [:]
        func nearest(_ r: Int, _ g: Int, _ b: Int, _ a: Int) -> UInt8 {
            let key = UInt32(r >> 3) << 24 | UInt32(g >> 2) << 16 | UInt32(b >> 3) << 8 | UInt32(a >> 3)
            if let hit = cache[key] { return hit }
            var best = 0, d = Int.max
            for (i, t) in table.enumerated() {
                let e = (t.0 - r) * (t.0 - r) * 3 + (t.1 - g) * (t.1 - g) * 5 + (t.2 - b) * (t.2 - b) * 2 + (t.3 - a) * (t.3 - a) * 6
                if e < d { d = e; best = i }
            }
            cache[key] = UInt8(best)
            return UInt8(best)
        }
        var index = [UInt8](repeating: 0, count: n)
        guard opaque else {
            for i in 0..<n { index[i] = nearest(ch(px[i], 0), ch(px[i], 1), ch(px[i], 2), ch(px[i], 3)) }
            return (palette, index)
        }
        // Gradasi dan foto diberi dither supaya tidak bergaris.
        var now = [Int](repeating: 0, count: (p.w + 2) * 3), next = now
        for y in 0..<p.h {
            for x in 0..<p.w {
                let c = px[y * p.w + x], o = (x + 1) * 3
                let v = (0..<3).map { min(max(ch(c, $0) + now[o + $0] / 16, 0), 255) }
                let q = nearest(v[0], v[1], v[2], 255)
                index[y * p.w + x] = q
                let t = table[Int(q)], e = [v[0] - t.0, v[1] - t.1, v[2] - t.2]
                for k in 0..<3 {
                    now[o + 3 + k] += e[k] * 7; next[o - 3 + k] += e[k] * 3; next[o + k] += e[k] * 5; next[o + 3 + k] += e[k]
                }
            }
            now = next
            next = [Int](repeating: 0, count: now.count)
        }
        return (palette, index)
    }

    // MARK: Pengiriman

    /// Bungkus unggahan: kepala + isi + CRC-32, sesuai protokol unggah band.
    static func envelope(_ file: Data, type: UInt8, from: Int) -> Data {
        var d = Data([0, type])
        d.append(md5(file)); d.le32(UInt32(file.count)); d.append(file.dropFirst(from))
        d.le32(crc32(d))
        return d
    }
    static func md5(_ d: Data) -> Data { Data(Insecure.MD5.hash(data: d)) }

    private static let crcTable: [UInt32] = (0..<256).map { i in
        (0..<8).reduce(UInt32(i)) { c, _ in c & 1 == 1 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
    }
    static func crc32(_ d: Data) -> UInt32 { ~d.reduce(~UInt32(0)) { crcTable[Int(($0 ^ UInt32($1)) & 0xFF)] ^ ($0 >> 8) } }
}

extension Data {
    mutating func le16(_ v: Int) { append(UInt8(truncatingIfNeeded: v)); append(UInt8(truncatingIfNeeded: v >> 8)) }
    mutating func le32(_ v: UInt32) { for s in stride(from: UInt32(0), to: 32, by: 8) { append(UInt8(truncatingIfNeeded: v >> s)) } }
}
