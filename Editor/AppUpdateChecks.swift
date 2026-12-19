// Release-catalog checks. The app build leaves this file empty.
// `swiftc -D APP_UPDATE_TEST` compiles it with AppUpdate.swift.
#if APP_UPDATE_TEST
import Darwin
import Foundation

@main
nonisolated enum AppUpdateChecks {
    static func main() {
        var failed = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            if !condition() {
                failed += 1
                FileHandle.standardError.write(Data("FAIL \(message)\n".utf8))
            }
        }
        func expectNoRelease(_ data: Data, _ message: String) {
            do {
                _ = try AppUpdateFeed.release(from: data)
                check(false, message)
            } catch let error as AppUpdateError {
                check(error == .noRelease, message)
            } catch {
                check(false, message)
            }
        }

        let older = AppVersion.parse("2.8.4")
        let mid = AppVersion.parse("2.8.10")
        let newer = AppVersion.parse("2.9.0")
        check(older == AppVersion.parse("v2.8.4"), "v prefix")
        check(older == AppVersion.parse("V2.8.4"), "V prefix")
        check(mid!.isNewer(than: older!), "2.8.10 newer than 2.8.4")
        check(newer!.isNewer(than: mid!), "2.9.0 newer than 2.8.10")
        check(older!.isNewer(than: older!) == false, "same is not newer")
        check(AppVersion.parse("2.8")!.sameRelease(as: AppVersion.parse("2.8.0")!), "missing part is zero")
        check(AppVersion.parse("2.8.4a") == nil, "trailing letter")
        check(AppVersion.parse("") == nil, "empty")
        check(AppVersion.parse("v") == nil, "bare v")
        check(AppVersion.parse("2..8") == nil, "empty part")

        check(AppUpdateFeed.version(inFileName: "EditForth-2.8.4-macOS.dmg") == AppVersion.parse("2.8.4"), "dmg name")
        check(AppUpdateFeed.version(inFileName: "EditForth-2.8.4-macOS.zip") == nil, "zip name")
        check(AppUpdateFeed.version(inFileName: "ZImager-1.9.3-macOS.dmg") == nil, "other product")

        let digest = "sha256:13da4d1b0143b6693f74c4e3b8bee3bcf19ca55112095799f43f2aab2b3c5fad"
        let image = asset(
            name: "EditForth-2.8.4-macOS.dmg",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
            size: 11_206_686,
            digest: digest
        )
        let readme = asset(
            name: "README.txt",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/README.txt",
            size: 100,
            digest: digest
        )
        do {
            let release = try AppUpdateFeed.release(from: catalog("\(readme),\(image)"))
            check(release.version == AppVersion.parse("2.8.4"), "catalog version")
            check(release.byteCount == 11_206_686, "catalog size")
            check(release.sha256 == "13da4d1b0143b6693f74c4e3b8bee3bcf19ca55112095799f43f2aab2b3c5fad", "catalog sha")
            check(
                release.downloadURL.absoluteString == "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
                "catalog url"
            )
        } catch {
            check(false, "catalog threw \(error)")
        }

        let upper = asset(
            name: "EditForth-2.8.4-macOS.dmg",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
            size: 10,
            digest: "SHA256:13DA4D1B0143B6693F74C4E3B8BEE3BCF19CA55112095799F43F2AAB2B3C5FAD"
        )
        do {
            let release = try AppUpdateFeed.release(from: catalog(upper))
            check(release.sha256 == "13da4d1b0143b6693f74c4e3b8bee3bcf19ca55112095799f43f2aab2b3c5fad", "upper digest")
        } catch {
            check(false, "upper digest threw")
        }

        let hex = "sha256:" + String(repeating: "ab", count: 32)
        let good = asset(
            name: "EditForth-2.8.4-macOS.dmg",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
            size: 10,
            digest: hex
        )
        let http = asset(
            name: "EditForth-2.8.4-macOS.dmg",
            url: "http://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
            size: 10,
            digest: hex
        )
        let other = asset(
            name: "EditForth-2.8.5-macOS.dmg",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.5/EditForth-2.8.5-macOS.dmg",
            size: 10,
            digest: hex
        )
        let missingDigest = """
        {"name":"EditForth-2.8.4-macOS.dmg","browser_download_url":"https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg","size":10}
        """
        expectNoRelease(catalog("\(good),\(good)"), "duplicate")
        expectNoRelease(catalog(http), "http")
        expectNoRelease(catalog(other, tag: "v2.8.4"), "name disagrees with tag")
        expectNoRelease(catalog(missingDigest), "missing digest")
        expectNoRelease(catalog(good, draft: true), "draft")
        expectNoRelease(catalog(good, prerelease: true), "prerelease")
        expectNoRelease(catalog(""), "no assets")
        expectNoRelease(catalog(asset(
            name: "EditForth-2.8.4-macOS.dmg",
            url: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg",
            size: 500_000_000,
            digest: hex
        )), "too large")
        expectNoRelease(Data("{}".utf8), "empty object")

        check(AppUpdateFeed.allows(URL(string: "https://api.github.com/repos/Win32Forth/EditForth/releases/latest")!), "api")
        check(AppUpdateFeed.allows(URL(string: "https://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg")!), "download")
        check(AppUpdateFeed.allows(URL(string: "https://release-assets.githubusercontent.com/github-production-release-asset/1")!), "release assets")
        check(AppUpdateFeed.allows(URL(string: "https://objects.githubusercontent.com/github-production-release-asset/1")!), "objects")
        check(AppUpdateFeed.allows(URL(string: "http://github.com/Win32Forth/EditForth/releases/download/v2.8.4/EditForth-2.8.4-macOS.dmg")!) == false, "http refused")
        check(AppUpdateFeed.allows(URL(string: "https://example.com/EditForth-2.8.4-macOS.dmg")!) == false, "example refused")
        check(AppUpdateFeed.allows(URL(string: "https://api.github.com/repos/Win32Forth/EditForth/releases/latest/extra")!) == false, "api extra")
        check(AppUpdateFeed.allows(URL(string: "https://github.com/Win32Forth/ZImage/releases/download/v1.9.3/ZImager-1.9.3-macOS.dmg")!) == false, "other repo")
        check(AppUpdateFeed.allows(URL(string: "https://evil.githubusercontent.com.example.com/a")!) == false, "lookalike host")

        let preferenceName = "EditForthUpdatePreferenceTests"
        let preferenceDefaults = UserDefaults(suiteName: preferenceName)!
        preferenceDefaults.removePersistentDomain(forName: preferenceName)
        check(AppUpdatePreference.checksAutomatically(preferenceDefaults), "missing automatic check is on")
        preferenceDefaults.set(false, forKey: AppUpdatePreference.automaticKey)
        check(AppUpdatePreference.checksAutomatically(preferenceDefaults) == false, "stored automatic check is off")
        preferenceDefaults.set(true, forKey: AppUpdatePreference.automaticKey)
        check(AppUpdatePreference.checksAutomatically(preferenceDefaults), "stored automatic check is on")
        preferenceDefaults.removePersistentDomain(forName: preferenceName)

        let keptRelease = AppUpdateRelease(
            version: AppVersion.parse("2.9.1")!,
            downloadURL: URL(string: "https://github.com/Win32Forth/EditForth/releases/download/v2.9.1/EditForth-2.9.1-macOS.dmg")!,
            byteCount: 3,
            sha256: "abc"
        )
        let downloadsRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("editforth-downloads-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: downloadsRoot, withIntermediateDirectories: true)
        let downloads = downloadsRoot.appendingPathComponent("Downloads", isDirectory: true)
        check(
            AppUpdateDownload.destination(release: keptRelease, downloads: downloads)?.lastPathComponent == "EditForth-2.9.1-macOS.dmg",
            "downloads name"
        )
        let mismatched = AppUpdateRelease(
            version: AppVersion.parse("2.9.1")!,
            downloadURL: URL(string: "https://github.com/Win32Forth/EditForth/releases/download/v2.9.1/EditForth-2.9.0-macOS.dmg")!,
            byteCount: 3,
            sha256: "abc"
        )
        check(AppUpdateDownload.destination(release: mismatched, downloads: downloads) == nil, "name disagrees with release")
        do {
            let incoming = downloadsRoot.appendingPathComponent("incoming.dmg")
            try Data("old".utf8).write(to: incoming)
            let placed = try AppUpdateDownload.placeVerifiedDownload(incoming, release: keptRelease, downloads: downloads)
            check(placed.lastPathComponent == "EditForth-2.9.1-macOS.dmg", "placed name")
            check(FileManager.default.fileExists(atPath: placed.path), "placed file stays")
            let newer = downloadsRoot.appendingPathComponent("incoming-2.dmg")
            try Data("new".utf8).write(to: newer)
            let replaced = try AppUpdateDownload.placeVerifiedDownload(newer, release: keptRelease, downloads: downloads)
            let replacedBytes = try Data(contentsOf: replaced)
            check(replacedBytes == Data("new".utf8), "same name is replaced")
            let other = AppUpdateRelease(
                version: AppVersion.parse("2.9.0")!,
                downloadURL: URL(string: "https://github.com/Win32Forth/EditForth/releases/download/v2.9.0/EditForth-2.9.0-macOS.dmg")!,
                byteCount: 3,
                sha256: "abc"
            )
            let olderFile = downloadsRoot.appendingPathComponent("older.dmg")
            try Data("older".utf8).write(to: olderFile)
            _ = try AppUpdateDownload.placeVerifiedDownload(olderFile, release: other, downloads: downloads)
            check(
                FileManager.default.fileExists(atPath: downloads.appendingPathComponent("EditForth-2.9.1-macOS.dmg").path),
                "older release file stays"
            )
            var refused = false
            do {
                _ = try AppUpdateDownload.placeVerifiedDownload(incoming, release: mismatched, downloads: downloads)
            } catch let error as AppUpdateError {
                refused = error == .untrusted
            }
            check(refused, "bad name is not placed")
            try? FileManager.default.removeItem(at: downloadsRoot)
        } catch {
            check(false, "downloads place threw \(error)")
            try? FileManager.default.removeItem(at: downloadsRoot)
        }

        let applications = URL(fileURLWithPath: "/Applications/EditForth.app")
        let xcode = URL(fileURLWithPath: "/Users/me/Library/Developer/Xcode/DerivedData/EditForth/Build/Products/Debug/EditForth.app")
        let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/EditForth.app")
        check(AppUpdatePlace.isXcodeBuild(xcode), "xcode path")
        check(AppUpdatePlace.isXcodeBuild(applications) == false, "applications is not xcode")
        check(AppUpdatePlace.isTranslocated(URL(fileURLWithPath: "/private/var/folders/x/AppTranslocation/ABC/d/EditForth.app")), "translocated")
        check(AppUpdatePlace.isDiskImage(URL(fileURLWithPath: "/")) == false, "root is not a disk image")

        let replaced = AppUpdatePlace.destination(
            bundle: applications,
            onDiskImage: false,
            translocated: false,
            developerID: true,
            canInstall: { $0.path == applications.path }
        )
        check(replaced.path == applications.path, "replace installed copy")

        let fromXcode = AppUpdatePlace.destination(
            bundle: xcode,
            onDiskImage: false,
            translocated: false,
            developerID: true,
            canInstall: { _ in true }
        )
        check(fromXcode.path == applications.path, "xcode installs to Applications")

        let fromDisk = AppUpdatePlace.destination(
            bundle: applications,
            onDiskImage: true,
            translocated: false,
            developerID: true,
            canInstall: { _ in true }
        )
        check(fromDisk.path == applications.path, "disk image installs to Applications")

        let atHome = AppUpdatePlace.destination(
            bundle: applications,
            onDiskImage: false,
            translocated: false,
            developerID: true,
            canInstall: { _ in false }
        )
        check(atHome.path == home.path, "home Applications")

        check(
            AppUpdatePlace.note(bundle: applications, destination: applications) == "Install replaces this copy, then reopens EditForth.",
            "replace note"
        )
        check(
            AppUpdatePlace.note(bundle: xcode, destination: applications) == "Install puts the new EditForth in the Applications folder, then opens it. This copy stays where it is.",
            "applications note"
        )
        check(
            AppUpdatePlace.note(bundle: xcode, destination: home) == "Install puts the new EditForth in Applications in your home folder, then opens it. This copy stays where it is.",
            "home note"
        )

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("editforth-update-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            check(AppUpdatePlace.canInstall(at: root.appendingPathComponent("EditForth.app")), "writable folder")
            let nested = root.appendingPathComponent("Applications", isDirectory: true).appendingPathComponent("EditForth.app")
            check(AppUpdatePlace.canInstall(at: nested), "missing Applications in a writable parent")
            try? FileManager.default.removeItem(at: root)
        } catch {
            check(false, "temp folder")
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("editforth-update-\(UUID().uuidString).bin")
        do {
            try Data("abc".utf8).write(to: url)
            let hexDigest = try AppUpdateFeed.sha256Hex(of: url)
            check(hexDigest == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "sha256 abc")
            try? FileManager.default.removeItem(at: url)
        } catch {
            check(false, "sha256 threw")
        }

        if failed != 0 {
            FileHandle.standardError.write(Data("\(failed) failed\n".utf8))
            Darwin.exit(1)
        }
        FileHandle.standardOutput.write(Data("app update checks passed\n".utf8))
    }

    private static func catalog(
        _ assets: String,
        tag: String = "v2.8.4",
        draft: Bool = false,
        prerelease: Bool = false
    ) -> Data {
        let json = """
        {"tag_name":"\(tag)","draft":\(draft),"prerelease":\(prerelease),"assets":[\(assets)]}
        """
        return Data(json.utf8)
    }

    private static func asset(name: String, url: String, size: Int, digest: String) -> String {
        """
        {"name":"\(name)","browser_download_url":"\(url)","size":\(size),"digest":"\(digest)"}
        """
    }
}
#endif
