import UniformTypeIdentifiers
import WebKit

/// Serves the app's own files to the web views as `motiff://app/<path>`, so the pages' modules load as modules do on
/// the web: the pages in Web/ (the score's and the roll's), the compiled modules the app bundles from src/shared/Scripts
/// (score, roll, layout, storage, playback and selection, as `src/ipad/App/project.yml` lists them) and tokens.css.
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "motiff"

    static func url(_ path: String) -> URL {
        URL(string: "\(scheme)://app/\(path)")!
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        // The pages' modules come one wave of imports at a time, each through the main thread: the switch test logs how
        // many and the main thread's time on them (`served=` in the probe).
        let start = DispatchTime.now().uptimeNanoseconds
        defer { ProbeCounts.shared.served(microseconds: Int((DispatchTime.now().uptimeNanoseconds - start) / 1000)) }
        guard let url = task.request.url, let root = Bundle.main.resourceURL else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        let file = root.appendingPathComponent(String(url.path.drop { $0 == "/" })).standardizedFileURL
        guard file.path.hasPrefix(root.standardizedFileURL.path), let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let type: String = switch file.pathExtension {
        case "html": "text/html"
        case "js", "mjs": "text/javascript"
        case "css": "text/css"
        case "json": "application/json"
        default: UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
        task.didReceive(URLResponse(url: url, mimeType: type, expectedContentLength: data.count, textEncodingName: "utf-8"))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
