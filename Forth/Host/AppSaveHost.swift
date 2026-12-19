//
//  AppSaveHost.swift
//  EditForth
//
//  APPSAVE writes a copy of this app plus the live dictionary. The copy
//  opens a console and runs MAIN. EditForth itself has no appsave.img,
//  so this file does not change a normal launch.
//

import Foundation
import Darwin
import MachO

/// Eight quads passed to `kernel_appsave_install`.
private struct AppSaveInstall {
    var dict: UInt64
    var dictNbytes: UInt64
    var heads: UInt64
    var views: UInt64
    var viewLen: UInt64
    var included: UInt64
    var includedLen: UInt64
    var includedCount: UInt64
}

enum AppSaveImage {
    static let magic = Data("EFAPPSV1".utf8)
    static let resourceName = "appsave.img"
    /// Heads blob from `kernel_appsave_query` (not the file header).
    static let headsBytes = 1280
    static let headerBytes = 128
    /// Cold word. Compiled IF, because an interpreted IF after CATCH faults.
    static let mainCatchLine = "APPSAVE-GO"

    private(set) static var loadError: String?
    private static var didInstall = false

    static var isTurnkey: Bool {
        imageURL() != nil
    }

    static func imageURL() -> URL? {
        Bundle.main.url(forResource: "appsave", withExtension: "img")
    }

    /// After `kernel_init`. No image means no work. A bad image leaves the fresh dictionary.
    static func installLoadedImage() {
        if didInstall { return }
        didInstall = true
        guard let url = imageURL() else { return }
        do {
            try install(file: url)
        } catch {
            loadError = error.localizedDescription
            fputs("APPSAVE: \(loadError ?? "image failed")\n", stderr)
        }
    }

    private static func install(file url: URL) throws {
        let data = try Data(contentsOf: url)
        let image = try ParsedImage(data: data)
        guard let span = mainExecutableSpan() else {
            throw AppSaveFailure("cannot read this executable")
        }
        let delta = span.base &- image.oldFbase
        var heads = Data(count: headsBytes)
        heads.replaceSubrange(0..<8, with: le64(image.dictBase))
        heads.replaceSubrange(8..<16, with: le64(image.here))
        heads.replaceSubrange(16..<24, with: le64(image.dictLimit))
        heads.replaceSubrange(24..<32, with: le64(image.lastCfa))
        heads.replaceSubrange(32..<40, with: le64(image.current))
        heads.replaceSubrange(40..<48, with: le64(image.searchN))
        heads.replaceSubrange(48..<56, with: le64(image.wordlistN))
        heads.replaceSubrange(56..<64, with: le64(image.viewFileN))
        heads.replaceSubrange(64..<1280, with: image.pointerTables)
        rebasePointers(in: &heads, oldBase: image.oldFbase, oldEnd: image.oldFbase &+ image.vmSize, delta: delta)
        var dict = image.dict
        rebaseWords(in: &dict, oldBase: image.oldFbase, oldEnd: image.oldFbase &+ image.vmSize, delta: delta)
        let liveBase = try liveDictionaryBase()
        let rebasedBase = load64(heads, 0)
        if rebasedBase != liveBase {
            throw AppSaveFailure("dictionary base does not match this executable")
        }
        if load64(heads, 8) &- liveBase != UInt64(dict.count) {
            throw AppSaveFailure("dictionary length does not match")
        }
        let views = image.views
        let included = image.included
        let rc: Int32 = heads.withUnsafeBytes { headRaw in
            dict.withUnsafeBytes { dictRaw in
                views.withUnsafeBytes { viewRaw in
                    included.withUnsafeBytes { incRaw in
                        var inn = AppSaveInstall(
                            dict: UInt64(UInt(bitPattern: dictRaw.baseAddress)),
                            dictNbytes: UInt64(dict.count),
                            heads: UInt64(UInt(bitPattern: headRaw.baseAddress)),
                            views: UInt64(UInt(bitPattern: viewRaw.baseAddress)),
                            viewLen: UInt64(views.count),
                            included: UInt64(UInt(bitPattern: incRaw.baseAddress)),
                            includedLen: UInt64(included.count),
                            includedCount: image.includedCount
                        )
                        return withUnsafePointer(to: &inn) { kernel_appsave_install($0) }
                    }
                }
            }
        }
        if rc != 0 {
            throw AppSaveFailure("dictionary overlay was refused")
        }
    }

    private static func liveDictionaryBase() throws -> UInt64 {
        var heads = Data(count: headsBytes)
        let rc: Int32 = heads.withUnsafeMutableBytes { raw in
            guard let p = raw.baseAddress else { return -1 }
            return kernel_appsave_query(p)
        }
        if rc < 0 { throw AppSaveFailure("cannot read the dictionary") }
        return load64(heads, 0)
    }
}

private struct AppSaveFailure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

private struct ParsedImage {
    var oldFbase: UInt64
    var vmSize: UInt64
    var dictBase: UInt64
    var here: UInt64
    var dictLimit: UInt64
    var lastCfa: UInt64
    var current: UInt64
    var searchN: UInt64
    var wordlistN: UInt64
    var viewFileN: UInt64
    var includedCount: UInt64
    var pointerTables: Data
    var views: Data
    var included: Data
    var dict: Data

    init(data: Data) throws {
        if data.count < AppSaveImage.headerBytes + 128 + 64 + 1024 {
            throw AppSaveFailure("image is too small")
        }
        if data.prefix(8) != AppSaveImage.magic {
            throw AppSaveFailure("image is not an APPSAVE file")
        }
        if load32(data, 8) != UInt32(AppSaveImage.headerBytes) {
            throw AppSaveFailure("image header size is wrong")
        }
        oldFbase = load64(data, 16)
        vmSize = load64(data, 24)
        dictBase = load64(data, 32)
        here = load64(data, 40)
        let dictN = load64(data, 48)
        dictLimit = load64(data, 56)
        lastCfa = load64(data, 64)
        current = load64(data, 72)
        searchN = load64(data, 80)
        wordlistN = load64(data, 88)
        viewFileN = load64(data, 96)
        let viewN = load64(data, 104)
        includedCount = load64(data, 112)
        let includedN = load64(data, 120)
        if vmSize == 0 || vmSize > (1 << 31) || dictN == 0 || dictN > (256 << 20) {
            throw AppSaveFailure("image sizes are not usable")
        }
        if here < dictBase || here &- dictBase != dictN || dictN > dictLimit {
            throw AppSaveFailure("dictionary range is not usable")
        }
        if searchN > 8 || wordlistN > 128 || viewFileN > 256 || includedCount > 64 {
            throw AppSaveFailure("image counts are not usable")
        }
        if viewN > (1 << 20) || includedN > (1 << 20) {
            throw AppSaveFailure("image is truncated")
        }
        let tables = 128 + 64 + 1024
        var cursor = AppSaveImage.headerBytes
        let tablesEnd = cursor + tables
        let viewEnd = tablesEnd + Int(viewN)
        let incEnd = viewEnd + Int(includedN)
        let dictEnd = incEnd + Int(dictN)
        if data.count < dictEnd {
            throw AppSaveFailure("image is truncated")
        }
        pointerTables = data.subdata(in: cursor..<tablesEnd)
        cursor = tablesEnd
        views = data.subdata(in: cursor..<viewEnd)
        included = data.subdata(in: viewEnd..<incEnd)
        dict = data.subdata(in: incEnd..<dictEnd)
    }
}

@_silgen_name("kernel_appsave_query")
private func kernel_appsave_query(_ heads: UnsafeMutableRawPointer?) -> Int32

@_silgen_name("kernel_appsave_view_span")
private func kernel_appsave_view_span(
    _ ptr: UnsafeMutablePointer<UInt64>?,
    _ nbytes: UnsafeMutablePointer<UInt64>?
)

@_silgen_name("kernel_appsave_included_span")
private func kernel_appsave_included_span(
    _ names: UnsafeMutablePointer<UInt64>?,
    _ nbytes: UnsafeMutablePointer<UInt64>?,
    _ count: UnsafeMutablePointer<UInt64>?
)

@_silgen_name("kernel_appsave_install")
private func kernel_appsave_install(_ inn: UnsafePointer<AppSaveInstall>?) -> Int32

@_cdecl("host_appsave")
func host_appsave(_ ptr: UnsafeRawPointer?, _ len: Int64) -> Int64 {
    guard let ptr, len > 0, len < 1024 else {
        fputs("APPSAVE: needs a name\n", stderr)
        return 1
    }
    let bytes = Data(bytes: ptr, count: Int(len))
    guard let name = String(data: bytes, encoding: .utf8),
          !name.isEmpty,
          !name.contains("\0"),
          name.unicodeScalars.allSatisfy({ !CharacterSet.whitespacesAndNewlines.contains($0) })
    else {
        fputs("APPSAVE: the name must be one word\n", stderr)
        return 1
    }
    guard let dest = appsaveDestination(name) else {
        fputs("APPSAVE: bad name\n", stderr)
        return 1
    }
    let mine = Bundle.main.bundleURL.resolvingSymlinksInPath().standardizedFileURL.path
    let destPath = dest.resolvingSymlinksInPath().standardizedFileURL.path
    if destPath == mine || mine.hasPrefix(destPath + "/") || destPath.hasPrefix(mine + "/") {
        fputs("APPSAVE: will not replace the running app\n", stderr)
        return 1
    }
    var probe = Data(count: AppSaveImage.headsBytes)
    let cores: Int32 = probe.withUnsafeMutableBytes { raw in
        kernel_appsave_query(raw.baseAddress)
    }
    if cores != 0 {
        fputs("APPSAVE: CORES is on; leave CORES before APPSAVE\n", stderr)
        return 1
    }
    do {
        try writeTurnkeyApp(at: dest)
        return 0
    } catch {
        fputs("APPSAVE: \(error.localizedDescription)\n", stderr)
        return 2
    }
}

private func appsaveDestination(_ name: String) -> URL? {
    let cwd = FileHost.shared.logicalCurrentDirectory
    let root = name.hasPrefix("/") ? name : (cwd as NSString).appendingPathComponent(name)
    var path = (root as NSString).standardizingPath
    if (path as NSString).pathExtension.lowercased() != "app" {
        path += ".app"
    }
    if path.isEmpty || path == "/" { return nil }
    return URL(fileURLWithPath: path, isDirectory: true)
}

private func writeTurnkeyApp(at dest: URL) throws {
    var headStore = Data(count: AppSaveImage.headsBytes)
    let cores: Int32 = headStore.withUnsafeMutableBytes { raw in
        kernel_appsave_query(raw.baseAddress)
    }
    if cores != 0 {
        throw AppSaveFailure("CORES is on; leave CORES before APPSAVE")
    }
    guard let span = mainExecutableSpan() else {
        throw AppSaveFailure("cannot read this executable")
    }
    let dictBase = load64(headStore, 0)
    let here = load64(headStore, 8)
    let dictLimit = load64(headStore, 16)
    if here <= dictBase || here &- dictBase > dictLimit {
        throw AppSaveFailure("dictionary range is empty")
    }
    let dictN = Int(here &- dictBase)
    if dictBase < span.base || dictBase >= span.base &+ span.size {
        throw AppSaveFailure("dictionary is outside this executable")
    }
    guard let dictPtr = UnsafeRawPointer(bitPattern: UInt(dictBase)) else {
        throw AppSaveFailure("dictionary address is unusable")
    }
    let dict = Data(bytes: dictPtr, count: dictN)
    var viewPtrBits: UInt64 = 0
    var viewLen: UInt64 = 0
    kernel_appsave_view_span(&viewPtrBits, &viewLen)
    var incPtrBits: UInt64 = 0
    var incLen: UInt64 = 0
    var incCount: UInt64 = 0
    kernel_appsave_included_span(&incPtrBits, &incLen, &incCount)
    let views = copyBytes(bits: viewPtrBits, count: viewLen)
    let included = copyBytes(bits: incPtrBits, count: incLen)
    var file = Data()
    file.append(AppSaveImage.magic)
    file.append(le32(UInt32(AppSaveImage.headerBytes)))
    file.append(le32(1))
    file.append(le64(span.base))
    file.append(le64(span.size))
    file.append(le64(dictBase))
    file.append(le64(here))
    file.append(le64(UInt64(dictN)))
    file.append(le64(dictLimit))
    file.append(contentsOf: headStore.subdata(in: 24..<64)) // last, current, counts
    file.append(le64(viewLen))
    file.append(le64(incCount))
    file.append(le64(incLen))
    if file.count != AppSaveImage.headerBytes {
        throw AppSaveFailure("internal header size \(file.count)")
    }
    file.append(headStore.subdata(in: 64..<AppSaveImage.headsBytes))
    file.append(views)
    file.append(included)
    file.append(dict)

    let fm = FileManager.default
    if fm.fileExists(atPath: dest.path) {
        var isDir: ObjCBool = false
        fm.fileExists(atPath: dest.path, isDirectory: &isDir)
        if !isDir.boolValue || dest.pathExtension.lowercased() != "app" {
            throw AppSaveFailure("\(dest.lastPathComponent) is not an app to replace")
        }
    }
    let parent = dest.deletingLastPathComponent()
    try fm.createDirectory(at: parent, withIntermediateDirectories: true)
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("appsave-\(UUID().uuidString).app", isDirectory: true)
    try? fm.removeItem(at: tmp)
    do {
        try fm.copyItem(at: Bundle.main.bundleURL, to: tmp)
        let res = tmp.appendingPathComponent("Contents/Resources", isDirectory: true)
        try fm.createDirectory(at: res, withIntermediateDirectories: true)
        try file.write(to: res.appendingPathComponent(AppSaveImage.resourceName), options: .atomic)
        let stem = dest.deletingPathExtension().lastPathComponent
        let ident = appsaveBundleID(stem)
        try patchPlist(in: tmp, display: stem, identifier: ident)
        try codesignAdHoc(tmp, identifier: ident)
        if fm.fileExists(atPath: dest.path) {
            _ = try fm.replaceItemAt(dest, withItemAt: tmp)
        } else {
            try fm.moveItem(at: tmp, to: dest)
        }
    } catch {
        try? fm.removeItem(at: tmp)
        throw error
    }
}

private func appsaveBundleID(_ stem: String) -> String {
    let body = stem.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
    let name = body.isEmpty ? "App" : String(String.UnicodeScalarView(body.prefix(48)))
    return "com.Win32Forth.EditForth.appsave.\(name)"
}

private func patchPlist(in app: URL, display: String, identifier: String) throws {
    let url = app.appendingPathComponent("Contents/Info.plist")
    guard var plist = NSDictionary(contentsOf: url) as? [String: Any] else {
        throw AppSaveFailure("Info.plist is missing")
    }
    plist["CFBundleIdentifier"] = identifier
    plist["CFBundleName"] = display
    plist["CFBundleDisplayName"] = display
    if !(plist as NSDictionary).write(to: url, atomically: true) {
        throw AppSaveFailure("Info.plist could not be written")
    }
}

private func codesignAdHoc(_ app: URL, identifier: String) throws {
    let ents = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
    <key>com.apple.security.app-sandbox</key><false/>
    <key>com.apple.security.cs.allow-jit</key><true/>
    <key>com.apple.security.cs.allow-unsigned-executable-memory</key><true/>
    <key>com.apple.security.cs.disable-library-validation</key><true/>
    </dict></plist>
    """
    let entsURL = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("appsave-\(UUID().uuidString).entitlements")
    try ents.write(to: entsURL, atomically: true, encoding: .utf8)
    defer { try? FileManager.default.removeItem(at: entsURL) }
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
    proc.arguments = [
        "--force", "--sign", "-",
        "--identifier", identifier,
        "--entitlements", entsURL.path,
        app.path,
    ]
    let err = Pipe()
    proc.standardError = err
    try proc.run()
    proc.waitUntilExit()
    if proc.terminationStatus != 0 {
        let text = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        throw AppSaveFailure("codesign failed \(text)")
    }
}

private func copyBytes(bits: UInt64, count: UInt64) -> Data {
    guard count > 0, let p = UnsafeRawPointer(bitPattern: UInt(bits)) else { return Data() }
    return Data(bytes: p, count: Int(count))
}

private func mainExecutableSpan() -> (base: UInt64, size: UInt64)? {
    var info = Dl_info()
    let sym = unsafeBitCast(
        host_appsave as @convention(c) (UnsafeRawPointer?, Int64) -> Int64,
        to: UnsafeRawPointer.self
    )
    guard dladdr(sym, &info) != 0, let fbase = info.dli_fbase else { return nil }
    let size = executableVMSize(fbase)
    if size == 0 || size > (1 << 31) { return nil }
    return (UInt64(UInt(bitPattern: fbase)), size)
}

/// Bytes from the Mach-O header through the last segment, skipping __PAGEZERO.
private func executableVMSize(_ headerPtr: UnsafeRawPointer) -> UInt64 {
    let header = headerPtr.assumingMemoryBound(to: mach_header_64.self).pointee
    if header.magic != MH_MAGIC_64 { return 0 }
    var p = headerPtr + MemoryLayout<mach_header_64>.size
    var textVM: UInt64 = 0
    var sawText = false
    var maxEnd: UInt64 = 0
    for _ in 0..<header.ncmds {
        let cmd = p.assumingMemoryBound(to: load_command.self).pointee
        if cmd.cmd == LC_SEGMENT_64 {
            let seg = p.assumingMemoryBound(to: segment_command_64.self).pointee
            let name = segmentName(seg)
            if name != "__PAGEZERO" {
                if name == "__TEXT" {
                    textVM = seg.vmaddr
                    sawText = true
                }
                let end = seg.vmaddr &+ seg.vmsize
                if end > maxEnd { maxEnd = end }
            }
        }
        if cmd.cmdsize < 8 { return 0 }
        p += Int(cmd.cmdsize)
    }
    if !sawText || maxEnd <= textVM { return 0 }
    return maxEnd &- textVM
}

private func segmentName(_ seg: segment_command_64) -> String {
    var raw = seg.segname
    return withUnsafePointer(to: &raw) { ptr in
        ptr.withMemoryRebound(to: CChar.self, capacity: 16) { String(cString: $0) }
    }
}

/// Rebase 8-byte cells whose value lies in the old image. Code fields are
/// 4-byte aligned, so that is the only alignment check.
private func rebaseWords(in data: inout Data, oldBase: UInt64, oldEnd: UInt64, delta: UInt64) {
    data.withUnsafeMutableBytes { raw in
        let n = raw.count / 8
        guard n > 0, let p = raw.baseAddress?.assumingMemoryBound(to: UInt64.self) else { return }
        for i in 0..<n {
            let v = p[i]
            if v >= oldBase && v < oldEnd && (v & 3) == 0 {
                p[i] = v &+ delta
            }
        }
    }
}

/// Counts at offsets 16, 40, 48, and 56 stay numbers. Every other quad is a pointer.
private func rebasePointers(in heads: inout Data, oldBase: UInt64, oldEnd: UInt64, delta: UInt64) {
    let skip: Set<Int> = [16, 40, 48, 56]
    heads.withUnsafeMutableBytes { raw in
        let n = raw.count / 8
        guard let p = raw.baseAddress?.assumingMemoryBound(to: UInt64.self) else { return }
        for i in 0..<n {
            if skip.contains(i * 8) { continue }
            let v = p[i]
            if v >= oldBase && v < oldEnd && (v & 3) == 0 {
                p[i] = v &+ delta
            }
        }
    }
}

private func le32(_ v: UInt32) -> Data {
    var x = v.littleEndian
    return Data(bytes: &x, count: 4)
}

private func le64(_ v: UInt64) -> Data {
    var x = v.littleEndian
    return Data(bytes: &x, count: 8)
}

private func load32(_ data: Data, _ offset: Int) -> UInt32 {
    let s = data.subdata(in: offset..<offset + 4)
    return s.withUnsafeBytes { UInt32(littleEndian: $0.load(as: UInt32.self)) }
}

private func load64(_ data: Data, _ offset: Int) -> UInt64 {
    let s = data.subdata(in: offset..<offset + 8)
    return s.withUnsafeBytes { UInt64(littleEndian: $0.load(as: UInt64.self)) }
}
