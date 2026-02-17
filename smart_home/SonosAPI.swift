//
//  SonosAPI.swift
//  smart_home
//
//  Created by Shan Mufti on 2026-02-06.
//

import Foundation

struct SonosNowPlaying {
    let isPlaying: Bool
    let trackTitle: String?
    let artist: String?
}

struct SonosAPI {
    let speakerIP: String

    func isPlaying() async throws -> SonosNowPlaying {
        let state = try await getTransportState()
        let position = try await getPositionInfo()
        return SonosNowPlaying(
            isPlaying: state == "PLAYING",
            trackTitle: position.title,
            artist: position.artist
        )
    }

    func play() async throws {
        let body = """
        <s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">
          <s:Body>
            <u:Play xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\">
              <InstanceID>0</InstanceID>
              <Speed>1</Speed>
            </u:Play>
          </s:Body>
        </s:Envelope>
        """
        _ = try await soapRequest(
            path: "/MediaRenderer/AVTransport/Control",
            action: "urn:schemas-upnp-org:service:AVTransport:1#Play",
            body: body
        )
    }

    func pause() async throws {
        let body = """
        <s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">
          <s:Body>
            <u:Pause xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\">
              <InstanceID>0</InstanceID>
            </u:Pause>
          </s:Body>
        </s:Envelope>
        """
        _ = try await soapRequest(
            path: "/MediaRenderer/AVTransport/Control",
            action: "urn:schemas-upnp-org:service:AVTransport:1#Pause",
            body: body
        )
    }

    private func getTransportState() async throws -> String {
        let body = """
        <s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">
          <s:Body>
            <u:GetTransportInfo xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\">
              <InstanceID>0</InstanceID>
            </u:GetTransportInfo>
          </s:Body>
        </s:Envelope>
        """
        let response = try await soapRequest(
            path: "/MediaRenderer/AVTransport/Control",
            action: "urn:schemas-upnp-org:service:AVTransport:1#GetTransportInfo",
            body: body
        )
        return extractTag("CurrentTransportState", in: response) ?? "STOPPED"
    }

    private func getPositionInfo() async throws -> (title: String?, artist: String?) {
        let body = """
        <s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\" s:encodingStyle=\"http://schemas.xmlsoap.org/soap/encoding/\">
          <s:Body>
            <u:GetPositionInfo xmlns:u=\"urn:schemas-upnp-org:service:AVTransport:1\">
              <InstanceID>0</InstanceID>
            </u:GetPositionInfo>
          </s:Body>
        </s:Envelope>
        """
        let response = try await soapRequest(
            path: "/MediaRenderer/AVTransport/Control",
            action: "urn:schemas-upnp-org:service:AVTransport:1#GetPositionInfo",
            body: body
        )
        let meta = extractTag("TrackMetaData", in: response) ?? ""
        let title = extractTag("dc:title", in: meta)
        let artist = extractTag("dc:creator", in: meta)
        return (title, artist)
    }

    private func soapRequest(path: String, action: String, body: String) async throws -> String {
        let url = URL(string: "http://\(speakerIP):1400\(path)")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("text/xml; charset=\"utf-8\"", forHTTPHeaderField: "Content-Type")
        req.setValue("\"\(action)\"", forHTTPHeaderField: "SOAPACTION")
        req.httpBody = body.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "SonosAPI", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Sonos HTTP error"
            ])
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func extractTag(_ tag: String, in xml: String) -> String? {
        let open = "<\(tag)>"
        let close = "</\(tag)>"
        guard let start = xml.range(of: open), let end = xml.range(of: close) else { return nil }
        return String(xml[start.upperBound..<end.lowerBound])
    }
}
