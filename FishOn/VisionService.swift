//
//  VisionService.swift
//  FishOn
//
//  Calls the FishOn vision proxy (Cloudflare Worker). The Anthropic key lives
//  on the Worker and never ships in the app binary.
//

import Foundation
import UIKit

enum VisionService {
    // Set this to your deployed Worker URL (wrangler prints it after `wrangler deploy`).
    private static let proxyURL = "https://REPLACE-WITH-YOUR-WORKER-URL.workers.dev"
    // Shared gate; matches FISHON_APP_SECRET on the Worker.
    private static let appSecret = Secrets.proxySecret

    struct Estimate {
        let lengthIn: Double
        let confidence: String
        let notes: String
    }

    enum VisionError: Error { case encode, http, parse, noKey }

    static func estimateLength(image: UIImage, species: String, hatchWidthIn: Double) async throws -> Estimate {
        guard !proxyURL.contains("REPLACE-WITH"), let url = URL(string: proxyURL) else { throw VisionError.noKey }
        guard let jpeg = image.jpegData(compressionQuality: 0.6) else { throw VisionError.encode }
        let b64 = jpeg.base64EncodedString()

        let payload: [String: Any] = [
            "image_base64": b64,
            "media_type": "image/jpeg",
            "species": species,
            "hatch_width_in": hatchWidthIn
        ]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(appSecret, forHTTPHeaderField: "X-FishOn-Key")
        req.timeoutInterval = 30
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw VisionError.http }

        // Worker returns Anthropic's response verbatim:
        // { content: [ { type:"text", text:"{...json...}" } ] }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let text = content.first(where: { ($0["type"] as? String) == "text" })?["text"] as? String
        else { throw VisionError.parse }

        let clean = text.replacingOccurrences(of: "```json", with: "")
                        .replacingOccurrences(of: "```", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let edata = clean.data(using: .utf8),
              let obj = try JSONSerialization.jsonObject(with: edata) as? [String: Any],
              let len = obj["length_in"] as? Double
        else { throw VisionError.parse }

        return Estimate(
            lengthIn: len,
            confidence: obj["confidence"] as? String ?? "—",
            notes: obj["notes"] as? String ?? ""
        )
    }
}
