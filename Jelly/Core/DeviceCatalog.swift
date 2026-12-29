//
//  DeviceCatalog.swift
//  Jelly
//
//  Full iPhone model catalog (iPhone 6 through the latest models) with the
//  official color finishes of every model, plus the runtime device detector:
//  model identifier (utsname), marketing name, iOS version and hardware color.
//

import SwiftUI
import UIKit
import Darwin

struct DeviceFinish: Equatable {
    let name: String
    let hex: UInt32
}

struct DeviceModel {
    let name: String
    let year: Int?
    let screen: Double?
    let finishes: [DeviceFinish]
}

struct DeviceIdentity {
    let identifier: String
    let modelName: String
    let osVersion: String
    let finishName: String?
    let finishHex: UInt32?
    let screen: Double?
    let year: Int?
    /// Apple's finish code for images: cover glass hex and housing hex
    /// ("3b3b3c-47ade5"), read from MobileGestalt when available.
    let colorCode: String?
}

extension Color {
    init(jellyHex hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum DeviceCatalog {
    static func model(for identifier: String) -> DeviceModel? { models[identifier] }

    static let genericFinishes: [DeviceFinish] = [
        DeviceFinish(name: "Black", hex: 0x2A2B2E),
        DeviceFinish(name: "White", hex: 0xF1F1EF),
        DeviceFinish(name: "Silver", hex: 0xD9DADB),
        DeviceFinish(name: "Blue", hex: 0x4A7BB5),
        DeviceFinish(name: "Green", hex: 0x7BAE8A),
        DeviceFinish(name: "Pink", hex: 0xEBC3CC),
        DeviceFinish(name: "Gold", hex: 0xE3C9A8)
    ]

    // MARK: - Finish definitions

    private static let spaceGray = DeviceFinish(name: "Space Gray", hex: 0x4B4D52)
    private static let silver = DeviceFinish(name: "Silver", hex: 0xD9DADB)
    private static let gold = DeviceFinish(name: "Gold", hex: 0xE3C9A8)
    private static let roseGold = DeviceFinish(name: "Rose Gold", hex: 0xE2B6AD)
    private static let black = DeviceFinish(name: "Black", hex: 0x1C1C1E)
    private static let white = DeviceFinish(name: "White", hex: 0xF4F4F2)
    private static let red = DeviceFinish(name: "(PRODUCT)RED", hex: 0xC8102E)
    private static let jetBlack = DeviceFinish(name: "Jet Black", hex: 0x0B0B0D)
    private static let yellow = DeviceFinish(name: "Yellow", hex: 0xF3E28D)
    private static let coral = DeviceFinish(name: "Coral", hex: 0xF58D7E)
    private static let midnightGreen = DeviceFinish(name: "Midnight Green", hex: 0x4E5B53)
    private static let graphite = DeviceFinish(name: "Graphite", hex: 0x4B4B4D)
    private static let pacificBlue = DeviceFinish(name: "Pacific Blue", hex: 0x2F4A66)
    private static let midnight = DeviceFinish(name: "Midnight", hex: 0x2E3641)
    private static let starlight = DeviceFinish(name: "Starlight", hex: 0xF1E6D6)
    private static let sierraBlue = DeviceFinish(name: "Sierra Blue", hex: 0x9BB8D3)
    private static let alpineGreen = DeviceFinish(name: "Alpine Green", hex: 0x566B5E)
    private static let deepPurple = DeviceFinish(name: "Deep Purple", hex: 0x5A4F6B)
    private static let spaceBlack = DeviceFinish(name: "Space Black", hex: 0x37373A)
    private static let blackTitanium = DeviceFinish(name: "Black Titanium", hex: 0x3C3B3F)
    private static let whiteTitanium = DeviceFinish(name: "White Titanium", hex: 0xE5E1DA)
    private static let blueTitanium = DeviceFinish(name: "Blue Titanium", hex: 0x3F4A5A)
    private static let naturalTitanium = DeviceFinish(name: "Natural Titanium", hex: 0xC0BAB0)
    private static let desertTitanium = DeviceFinish(name: "Desert Titanium", hex: 0xBFA48F)
    private static let ultramarine = DeviceFinish(name: "Ultramarine", hex: 0x6F7FE0)
    private static let teal = DeviceFinish(name: "Teal", hex: 0xB9E3D8)
    private static let lavender = DeviceFinish(name: "Lavender", hex: 0xD7C8E8)
    private static let mistBlue = DeviceFinish(name: "Mist Blue", hex: 0xA7C4DD)
    private static let sage = DeviceFinish(name: "Sage", hex: 0xB8C9B4)
    private static let cosmicOrange = DeviceFinish(name: "Cosmic Orange", hex: 0xE07A3F)
    private static let deepBlue = DeviceFinish(name: "Deep Blue", hex: 0x2B3A55)
    private static let cloudWhite = DeviceFinish(name: "Cloud White", hex: 0xF2F2F2)
    private static let lightGold = DeviceFinish(name: "Light Gold", hex: 0xE8DCC0)
    private static let skyBlue = DeviceFinish(name: "Sky Blue", hex: 0xC6D9EA)

    // MARK: - Model catalog

    private static let models: [String: DeviceModel] = {
        var map: [String: DeviceModel] = [:]

        func add(_ identifiers: [String], _ model: DeviceModel) {
            for id in identifiers { map[id] = model }
        }

        add(["iPhone7,1"], DeviceModel(name: "iPhone 6 Plus", year: 2014, screen: 5.5, finishes: [spaceGray, silver, gold]))
        add(["iPhone7,2"], DeviceModel(name: "iPhone 6", year: 2014, screen: 4.7, finishes: [spaceGray, silver, gold]))

        let phone6sFinishes = [spaceGray, silver, gold, roseGold]
        add(["iPhone8,1"], DeviceModel(name: "iPhone 6s", year: 2015, screen: 4.7, finishes: phone6sFinishes))
        add(["iPhone8,2"], DeviceModel(name: "iPhone 6s Plus", year: 2015, screen: 5.5, finishes: phone6sFinishes))
        add(["iPhone8,4"], DeviceModel(name: "iPhone SE", year: 2016, screen: 4.0, finishes: phone6sFinishes))

        let phone7Finishes = [black, silver, gold, roseGold, jetBlack, red]
        add(["iPhone9,1", "iPhone9,3"], DeviceModel(name: "iPhone 7", year: 2016, screen: 4.7, finishes: phone7Finishes))
        add(["iPhone9,2", "iPhone9,4"], DeviceModel(name: "iPhone 7 Plus", year: 2016, screen: 5.5, finishes: phone7Finishes))

        let phone8Finishes = [spaceGray, silver, gold, red]
        add(["iPhone10,1", "iPhone10,4"], DeviceModel(name: "iPhone 8", year: 2017, screen: 4.7, finishes: phone8Finishes))
        add(["iPhone10,2", "iPhone10,5"], DeviceModel(name: "iPhone 8 Plus", year: 2017, screen: 5.5, finishes: phone8Finishes))
        add(["iPhone10,3", "iPhone10,6"], DeviceModel(name: "iPhone X", year: 2017, screen: 5.8, finishes: [spaceGray, silver]))

        let xsFinishes = [spaceGray, silver, gold]
        add(["iPhone11,2"], DeviceModel(name: "iPhone XS", year: 2018, screen: 5.8, finishes: xsFinishes))
        add(["iPhone11,4", "iPhone11,6"], DeviceModel(name: "iPhone XS Max", year: 2018, screen: 6.5, finishes: xsFinishes))
        add(["iPhone11,8"], DeviceModel(name: "iPhone XR", year: 2018, screen: 6.1, finishes: [
            black, white, red, yellow, coral, DeviceFinish(name: "Blue", hex: 0x4A9BD1)
        ]))

        add(["iPhone12,1"], DeviceModel(name: "iPhone 11", year: 2019, screen: 6.1, finishes: [
            black, white, red, yellow, DeviceFinish(name: "Green", hex: 0xA8D5A2), DeviceFinish(name: "Purple", hex: 0xC9B6E4)
        ]))
        let pro11Finishes = [spaceGray, silver, gold, midnightGreen]
        add(["iPhone12,3"], DeviceModel(name: "iPhone 11 Pro", year: 2019, screen: 5.8, finishes: pro11Finishes))
        add(["iPhone12,5"], DeviceModel(name: "iPhone 11 Pro Max", year: 2019, screen: 6.5, finishes: pro11Finishes))
        add(["iPhone12,8"], DeviceModel(name: "iPhone SE (2nd generation)", year: 2020, screen: 4.7, finishes: [black, white, red]))

        let phone12Finishes = [black, white, red, DeviceFinish(name: "Green", hex: 0xA7D8C1), DeviceFinish(name: "Blue", hex: 0x2F6FB3), DeviceFinish(name: "Purple", hex: 0xC9B7E8)]
        add(["iPhone13,1"], DeviceModel(name: "iPhone 12 mini", year: 2020, screen: 5.4, finishes: phone12Finishes))
        add(["iPhone13,2"], DeviceModel(name: "iPhone 12", year: 2020, screen: 6.1, finishes: phone12Finishes))
        let pro12Finishes = [graphite, silver, gold, pacificBlue]
        add(["iPhone13,3"], DeviceModel(name: "iPhone 12 Pro", year: 2020, screen: 6.1, finishes: pro12Finishes))
        add(["iPhone13,4"], DeviceModel(name: "iPhone 12 Pro Max", year: 2020, screen: 6.7, finishes: pro12Finishes))

        let phone13Finishes = [midnight, starlight, DeviceFinish(name: "Blue", hex: 0x4A6C94), DeviceFinish(name: "Pink", hex: 0xF2C5CF), red, DeviceFinish(name: "Green", hex: 0x5A8F6B)]
        add(["iPhone14,4"], DeviceModel(name: "iPhone 13 mini", year: 2021, screen: 5.4, finishes: phone13Finishes))
        add(["iPhone14,5"], DeviceModel(name: "iPhone 13", year: 2021, screen: 6.1, finishes: phone13Finishes))
        let pro13Finishes = [sierraBlue, silver, gold, graphite, alpineGreen]
        add(["iPhone14,2"], DeviceModel(name: "iPhone 13 Pro", year: 2021, screen: 6.1, finishes: pro13Finishes))
        add(["iPhone14,3"], DeviceModel(name: "iPhone 13 Pro Max", year: 2021, screen: 6.7, finishes: pro13Finishes))
        add(["iPhone14,6"], DeviceModel(name: "iPhone SE (3rd generation)", year: 2022, screen: 4.7, finishes: [midnight, starlight, red]))

        let phone14Finishes = [midnight, starlight, DeviceFinish(name: "Blue", hex: 0xA6C1DA), DeviceFinish(name: "Purple", hex: 0xC6B8D9), red, yellow]
        add(["iPhone14,7"], DeviceModel(name: "iPhone 14", year: 2022, screen: 6.1, finishes: phone14Finishes))
        add(["iPhone14,8"], DeviceModel(name: "iPhone 14 Plus", year: 2022, screen: 6.7, finishes: phone14Finishes))
        let pro14Finishes = [deepPurple, gold, silver, spaceBlack]
        add(["iPhone15,2"], DeviceModel(name: "iPhone 14 Pro", year: 2022, screen: 6.1, finishes: pro14Finishes))
        add(["iPhone15,3"], DeviceModel(name: "iPhone 14 Pro Max", year: 2022, screen: 6.7, finishes: pro14Finishes))

        let phone15Finishes = [
            DeviceFinish(name: "Black", hex: 0x3A3B3D),
            DeviceFinish(name: "Blue", hex: 0xD1DDE8),
            DeviceFinish(name: "Green", hex: 0xC9DBC9),
            DeviceFinish(name: "Yellow", hex: 0xEFE5B5),
            DeviceFinish(name: "Pink", hex: 0xF2D3D7)
        ]
        add(["iPhone15,4"], DeviceModel(name: "iPhone 15", year: 2023, screen: 6.1, finishes: phone15Finishes))
        add(["iPhone15,5"], DeviceModel(name: "iPhone 15 Plus", year: 2023, screen: 6.7, finishes: phone15Finishes))
        let pro15Finishes = [blackTitanium, whiteTitanium, blueTitanium, naturalTitanium]
        add(["iPhone16,1"], DeviceModel(name: "iPhone 15 Pro", year: 2023, screen: 6.1, finishes: pro15Finishes))
        add(["iPhone16,2"], DeviceModel(name: "iPhone 15 Pro Max", year: 2023, screen: 6.7, finishes: pro15Finishes))

        let phone16Finishes = [
            black, white, DeviceFinish(name: "Pink", hex: 0xF7C8D0), teal, ultramarine,
            DeviceFinish(name: "Green", hex: 0xCFE8C4)
        ]
        add(["iPhone17,3"], DeviceModel(name: "iPhone 16", year: 2024, screen: 6.1, finishes: phone16Finishes))
        add(["iPhone17,4"], DeviceModel(name: "iPhone 16 Plus", year: 2024, screen: 6.7, finishes: phone16Finishes))
        let pro16Finishes = [blackTitanium, whiteTitanium, naturalTitanium, desertTitanium]
        add(["iPhone17,1"], DeviceModel(name: "iPhone 16 Pro", year: 2024, screen: 6.3, finishes: pro16Finishes))
        add(["iPhone17,2"], DeviceModel(name: "iPhone 16 Pro Max", year: 2024, screen: 6.9, finishes: pro16Finishes))
        add(["iPhone17,5"], DeviceModel(name: "iPhone 16e", year: 2025, screen: 6.1, finishes: [black, white]))

        add(["iPhone18,3"], DeviceModel(name: "iPhone 17", year: 2025, screen: 6.3, finishes: [
            black, white, mistBlue, sage, lavender
        ]))
        add(["iPhone18,1"], DeviceModel(name: "iPhone 17 Pro", year: 2025, screen: 6.3, finishes: [
            silver, cosmicOrange, deepBlue
        ]))
        add(["iPhone18,2"], DeviceModel(name: "iPhone 17 Pro Max", year: 2025, screen: 6.9, finishes: [
            silver, cosmicOrange, deepBlue
        ]))
        add(["iPhone18,4"], DeviceModel(name: "iPhone Air", year: 2025, screen: 6.5, finishes: [
            DeviceFinish(name: "Space Black", hex: 0x2F3033), cloudWhite, lightGold, skyBlue
        ]))
        add(["iPhone18,5"], DeviceModel(name: "iPhone 17e", year: 2026, screen: 6.1, finishes: [black, white, DeviceFinish(name: "Pink", hex: 0xF2C5CF)]))

        add(["iPhone19,2"], DeviceModel(name: "iPhone 18 Pro", year: 2026, screen: 6.3, finishes: [blackTitanium, whiteTitanium, naturalTitanium, deepBlue]))
        add(["iPhone19,3", "iPhone19,7"], DeviceModel(name: "iPhone 18 Pro Max", year: 2026, screen: 6.9, finishes: [blackTitanium, whiteTitanium, naturalTitanium, deepBlue]))
        add(["iPhone19,4"], DeviceModel(name: "iPhone Duo", year: 2026, screen: 7.8, finishes: [black, white, silver]))

        return map
    }()

    // MARK: - Runtime detection

    static let current: DeviceIdentity = detect()

    private static func detect() -> DeviceIdentity {
        var info = utsname()
        uname(&info)
        let identifier = withUnsafeBytes(of: &info.machine) { raw -> String in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
        let model = models[identifier]
        let isSimulator = identifier == "x86_64" || identifier == "arm64"
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"

        if isSimulator {
            return DeviceIdentity(
                identifier: identifier,
                modelName: "iPhone 17 Pro",
                osVersion: osVersion,
                finishName: "Deep Blue",
                finishHex: 0x2B3A55,
                screen: 6.3,
                year: 2025,
                colorCode: nil
            )
        }

        var modelName = model?.name
        if modelName == nil {
            if let marketing = mgString("marketing-name"), !marketing.isEmpty {
                modelName = marketing
            } else if let art = mgString("ArtworkDeviceProductDescription"), !art.isEmpty {
                modelName = art
            } else {
                modelName = identifier.isEmpty ? "iPhone" : identifier
            }
        }
        modelName = modelName?.replacingOccurrences(of: " (US)", with: "")

        let palette = model?.finishes ?? genericFinishes

        var finish: DeviceFinish?
        var rgb = rgbFromNumber(mgAnswer("DeviceEnclosureRGBColor"))
        if rgb == nil { rgb = rgbFromNumber(mgAnswer("DeviceRGBColor")) }
        if let rgb {
            finish = nearestFinish(to: rgb, in: palette)
        } else if let rawColor = mgAnswer("DeviceEnclosureColor") ?? mgAnswer("DeviceColor") {
            if let hexRGB = rgbFromColorValue(rawColor) {
                finish = nearestFinish(to: hexRGB, in: palette)
            } else if let code = numericCode(from: rawColor) {
                finish = matchedFinish(forCode: code, in: palette)
            }
        }

        let colorCode = mgColorCode(
            glass: mgAnswer("DeviceCoverGlassColor"),
            housing: mgAnswer("DeviceHousingColor")
        )

        return DeviceIdentity(
            identifier: identifier,
            modelName: modelName ?? "iPhone",
            osVersion: osVersion,
            finishName: finish?.name,
            finishHex: finish?.hex ?? 0x2E3641,
            screen: model?.screen,
            year: model?.year,
            colorCode: colorCode
        )
    }

    // MARK: - MobileGestalt color code

    /// Apple's account image CDN identifies a finish by its cover glass and
    /// housing hex colors, the two values MobileGestalt reports for the phone.
    private static func mgColorCode(glass: Any?, housing: Any?) -> String? {
        if let text = glass as? String {
            let parts = text.lowercased().split(separator: "-").map(String.init)
            if parts.count == 2, isValidHex(parts[0]), isValidHex(parts[1]) {
                return "\(parts[0])-\(parts[1])"
            }
        }
        guard let g = hexComponent(glass), let h = hexComponent(housing) else { return nil }
        return "\(g)-\(h)"
    }

    private static func isValidHex(_ text: String) -> Bool {
        text.count == 6 && UInt32(text, radix: 16) != nil
    }

    private static func hexComponent(_ value: Any?) -> String? {
        if let text = value as? String {
            let cleaned = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            return isValidHex(cleaned) ? cleaned : nil
        }
        if let number = value as? NSNumber {
            return String(format: "%06x", number.uint32Value & 0xFFFFFF)
        }
        return nil
    }

    // MARK: - MobileGestalt

    private static let mgHandle: UnsafeMutableRawPointer? = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY)

    private static func mgAnswer(_ key: String) -> Any? {
        guard let handle = mgHandle, let sym = dlsym(handle, "MGCopyAnswer") else { return nil }
        typealias AnswerFn = @convention(c) (CFString) -> Unmanaged<CFTypeRef>?
        let fn = unsafeBitCast(sym, to: AnswerFn.self)
        guard let value = fn(key as CFString) else { return nil }
        return value.takeRetainedValue()
    }

    private static func mgString(_ key: String) -> String? {
        mgAnswer(key) as? String
    }

    private static func rgbFromNumber(_ value: Any?) -> (Int, Int, Int)? {
        guard let number = value as? NSNumber else { return nil }
        let raw = number.intValue
        guard raw > 0 else { return nil }
        return ((raw >> 16) & 0xFF, (raw >> 8) & 0xFF, raw & 0xFF)
    }

    private static func rgbFromColorValue(_ value: Any) -> (Int, Int, Int)? {
        let text: String
        if let string = value as? String {
            text = string.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        } else if let number = value as? NSNumber {
            let raw = number.intValue
            guard raw > 0xFFFF else { return nil }
            return ((raw >> 16) & 0xFF, (raw >> 8) & 0xFF, raw & 0xFF)
        } else {
            return nil
        }
        if text.contains(",") {
            let parts = text.split(separator: ",").compactMap {
                Double($0.trimmingCharacters(in: .whitespaces))
            }
            if parts.count >= 3 {
                func scale(_ value: Double) -> Int {
                    let scaled = value <= 1.0 ? value * 255.0 : value
                    return Int(max(0, min(255, scaled.rounded())))
                }
                return (scale(parts[0]), scale(parts[1]), scale(parts[2]))
            }
        }
        guard text.count == 6, let hex = UInt32(text, radix: 16) else { return nil }
        return (Int((hex >> 16) & 0xFF), Int((hex >> 8) & 0xFF), Int(hex & 0xFF))
    }

    private static func numericCode(from value: Any) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    private static func nearestFinish(to rgb: (Int, Int, Int), in palette: [DeviceFinish]) -> DeviceFinish {
        var best = palette.first ?? DeviceFinish(name: "Black", hex: 0x2E3641)
        var bestDistance = Int.max
        for finish in palette {
            let fr = Int((finish.hex >> 16) & 0xFF)
            let fg = Int((finish.hex >> 8) & 0xFF)
            let fb = Int(finish.hex & 0xFF)
            let dr = rgb.0 - fr
            let dg = rgb.1 - fg
            let db = rgb.2 - fb
            let distance = dr * dr * 2 + dg * dg * 4 + db * db * 2
            if distance < bestDistance {
                bestDistance = distance
                best = finish
            }
        }
        return best
    }

    private static func matchedFinish(forCode code: Int, in palette: [DeviceFinish]) -> DeviceFinish? {
        let keywords: [String]
        switch code {
        case 1: keywords = ["Black Titanium", "Space Black", "Midnight", "Graphite", "Space Gray", "Black", "Jet Black"]
        case 2: keywords = ["White Titanium", "Starlight", "Cloud White", "Silver", "White"]
        case 3: keywords = ["Gold", "Light Gold"]
        case 4: keywords = ["Rose Gold"]
        case 5: keywords = ["Jet Black"]
        case 6: keywords = ["(PRODUCT)RED", "Red"]
        case 7: keywords = ["Yellow"]
        case 8: keywords = ["Coral"]
        case 9: keywords = ["Blue", "Mist Blue", "Sky Blue", "Deep Blue", "Sierra Blue", "Pacific Blue", "Teal"]
        default: keywords = []
        }
        for keyword in keywords {
            if let match = palette.first(where: { $0.name.localizedCaseInsensitiveContains(keyword) }) {
                return match
            }
        }
        return nil
    }
}
