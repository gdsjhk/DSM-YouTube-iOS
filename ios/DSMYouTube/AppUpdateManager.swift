import Foundation

struct AppUpdateInfo: Identifiable {
    let id = UUID()
    let oldVersionLabel: String
    let newVersionLabel: String
    let fileName: String
    let downloadPageURL: URL
}

enum AppUpdateManager {
    private static let folderKey = "gvgw578ulx34l"
    private static let apiTemplate =
        "https://www.mediafire.com/api/1.4/folder/get_content.php?folder_key=%@&content_type=files&response_format=json&chunk=%d"

    static var currentVersionName: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "2026.12.06"
    }

    static func checkForUpdate(completion: @escaping (AppUpdateInfo?) -> Void) {
        let localParts = parseVersionParts(currentVersionName)
        let urlString = String(format: apiTemplate, folderKey, 1)
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15",
            forHTTPHeaderField: "User-Agent"
        )

        URLSession.shared.dataTask(with: request) { data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let response = json["response"] as? [String: Any],
                  let folderContent = response["folder_content"] as? [String: Any],
                  let files = folderContent["files"] as? [[String: Any]] else {
                DispatchQueue.main.async { completion(nil) }
                return
            }

            var bestCandidate: (name: String, parts: [Int], url: URL)?
            for file in files {
                guard let fileName = file["filename"] as? String,
                      fileName.lowercased().hasSuffix(".ipa") else { continue }

                let links = file["links"] as? [String: Any]
                let normalDownload = (links?["normal_download"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let quickKey = (file["quickkey"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let pageString = !normalDownload.isEmpty
                    ? normalDownload
                    : (!quickKey.isEmpty ? "https://www.mediafire.com/file/\(quickKey)/" : "")

                guard let pageURL = URL(string: pageString) else { continue }
                let parts = parseVersionParts(fileName)
                if let currentBest = bestCandidate {
                    if compareVersions(parts, currentBest.parts) > 0 {
                        bestCandidate = (fileName, parts, pageURL)
                    }
                } else {
                    bestCandidate = (fileName, parts, pageURL)
                }
            }

            if let latest = bestCandidate, compareVersions(latest.parts, localParts) > 0 {
                let info = AppUpdateInfo(
                    oldVersionLabel: "DSM-YouTube V\(currentVersionName).ipa",
                    newVersionLabel: latest.name,
                    fileName: latest.name,
                    downloadPageURL: latest.url
                )
                DispatchQueue.main.async { completion(info) }
            } else {
                DispatchQueue.main.async { completion(nil) }
            }
        }.resume()
    }

    static func parseVersionParts(_ input: String) -> [Int] {
        let cleaned = input.replacingOccurrences(of: ".ipa", with: "", options: [.caseInsensitive, .anchored, .backwards])
        let patterns = [
            "[vV]\\s*(\\d+(?:[._-]\\d+)*)",
            "(\\d{4}[._-]\\d{1,2}[._-]\\d{1,2}(?:[._-]\\d+)?)",
            "(\\d+(?:[._-]\\d+)+)"
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)),
               let range = Range(match.range(at: 1), in: cleaned) {
                let parts = cleaned[range]
                    .split { $0 == "." || $0 == "_" || $0 == "-" }
                    .compactMap { Int($0) }
                if !parts.isEmpty { return parts }
            }
        }
        return []
    }

    static func compareVersions(_ remote: [Int], _ local: [Int]) -> Int {
        let maxLen = max(remote.count, local.count)
        for i in 0..<maxLen {
            let r = i < remote.count ? remote[i] : 0
            let l = i < local.count ? local[i] : 0
            if r != l { return r > l ? 1 : -1 }
        }
        return 0
    }
}
