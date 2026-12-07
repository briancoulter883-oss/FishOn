//
//  VisionService.swift
//  FishOn
//
//  Created by Brian Coulter on 11/12/26.
//

import Foundation
import UIKit

enum VisionService {
    // Your Anthropic API key — personal sideloaded build only.
    private static let apiKey = Secrets.anthropicAPIKey

    struct Estimate {
        let lengthIn: Double
        let confidence: String
        let notes: String
    }

    enum VisionError: Error { case encode, http, parse, noKey }

    static func estimateLength(image: UIImage, species: String, hatchWidthIn: Double) async throws -> Estimate {
        guard apiKey != "YOUR_KEY_HERE", !apiKey.isEmpty else { throw VisionError.noKey }
        guard let jpeg = image.jpegData(compressionQuality: 0.6) else { throw VisionError.encode }
        let b64 = jpeg.base64EncodedString()

        let prompt = """
        This is a photo of a \(species) laid alongside a boat floor hatch. The hatch width visible in the photo is \(hatchWidthIn) inches. Using the hatch as your scale reference, estimate the total length of the fish from tip of jaw to fork of tail in inches. Return ONLY a JSON object: {"length_in": 28.5, "confidence": "high|medium|low", "notes": "brief note"}. No other text.
        """

        let body: [String: Any] = [
            "model": "claude-sonnet-4-6",
            "max_tokens": 300,
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "image",
                     "source": ["type": "base64", "media_type": "image/jpeg", "data": b64]],
                    ["type": "text", "text": prompt]
                ]
            ]]
        ]

        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { throw VisionError.http }

        // Response: { content: [ { type:"text", text:"{...json...}" } ] }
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
