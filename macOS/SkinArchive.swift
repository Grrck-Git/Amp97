import Foundation

enum SkinArchive {
  enum Problem: LocalizedError {
    case invalid, unsupported, missing
    var errorDescription: String? {
      switch self {
      case .invalid: return "Damaged skin archive or bitmap."
      case .unsupported: return "Choose a classic, unencrypted Winamp 2 ZIP or WSZ under 16 MiB."
      case .missing: return "This skin needs a 275 × 116 MAIN.BMP."
      }
    }
  }

  static let names: Set<String> = [
    "main.bmp", "titlebar.bmp", "text.bmp", "numbers.bmp", "nums_ex.bmp",
    "playpaus.bmp", "posbar.bmp", "cbuttons.bmp", "shufrep.bmp", "eqmain.bmp",
    "eq_ex.bmp", "pledit.bmp", "pledit.txt", "viscolor.txt",
  ]

  static func load(_ url: URL) throws -> [String: Data] {
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let limit = 16 * 1024 * 1024
    guard let bytes = try handle.read(upToCount: limit), bytes.count < limit else {
      throw Problem.unsupported
    }
    return try read(bytes)
  }

  // Read the central directory so nested folders and data descriptors work.
  // Names are dictionary keys only. No entry is ever extracted to disk.
  static func read(_ bytes: Data) throws -> [String: Data] {
    func u16(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
    func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
    guard bytes.startIndex == 0, bytes.count >= 22,
      let end = stride(from: bytes.count - 22, through: max(0, bytes.count - 65557), by: -1)
        .first(where: { u32($0) == 0x0605_4b50 && $0 + 22 + u16($0 + 20) == bytes.count })
    else { throw Problem.invalid }
    let count = u16(end + 10)
    var cursor = u32(end + 16)
    let directory = cursor
    guard count <= 1024, u32(end + 4) == 0, cursor + u32(end + 12) == end else {
      throw Problem.unsupported
    }
    var files = [String: Data]()
    var remaining = 16 * 1024 * 1024
    for _ in 0..<count {
      let c = cursor
      guard c + 46 <= end, u32(c) == 0x0201_4b50 else { throw Problem.invalid }
      let nameEnd = c + 46 + u16(c + 28)
      cursor = nameEnd + u16(c + 30) + u16(c + 32)
      guard cursor <= end else { throw Problem.invalid }
      let path = String(decoding: bytes[c + 46..<nameEnd], as: UTF8.self).replacingOccurrences(
        of: "\\", with: "/")
      guard !path.hasSuffix("/"), !path.contains("__MACOSX/"),
        let key = path.split(separator: "/").last?.lowercased(),
        names.contains(key), files[key] == nil
      else { continue }
      let local = u32(c + 42)
      let compressed = u32(c + 20)
      let size = u32(c + 24)
      if size == 0 { continue }
      guard u16(c + 8) & 1 == 0, size <= remaining,
        size <= (key.hasSuffix(".txt") ? 65536 : 4_194_304)
      else { throw Problem.unsupported }
      guard local + 30 <= directory, u32(local) == 0x0403_4b50 else { throw Problem.invalid }
      let start = local + 30 + u16(local + 26) + u16(local + 28)
      guard compressed > 0, start + compressed <= directory else { throw Problem.invalid }
      let source = bytes.subdata(in: start..<start + compressed)
      var result: Data
      switch u16(c + 10) {
      case 0 where compressed == size: result = source
      case 8:
        result = Data(count: size)
        let ok = source.withUnsafeBytes { input in
          result.withUnsafeMutableBytes { output in
            amp_inflate(
              input.bindMemory(to: UInt8.self).baseAddress, UInt32(compressed),
              output.bindMemory(to: UInt8.self).baseAddress, UInt32(size))
          }
        }
        guard ok != 0 else { throw Problem.invalid }
      default: throw Problem.unsupported
      }
      let crc = result.withUnsafeBytes {
        crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, UInt32(size))
      }
      guard Int(crc) == u32(c + 16) else { throw Problem.invalid }
      files[key] = result
      remaining -= size
    }
    guard files["main.bmp"] != nil else { throw Problem.missing }
    return files
  }
}
