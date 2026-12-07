//
//  LiveTCPSource.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Network

// Connects to the YDWG-02 over TCP and streams NMEA sentences.
final class LiveTCPSource: NMEASource {
    private let host: NWEndpoint.Host
    private let port: NWEndpoint.Port
    private let onData: (BoatData) -> Void
    private let onStatus: (String) -> Void
    private var conn: NWConnection?
    private var data = BoatData()
    private var buffer = Data()
    private var running = false

    init(host: String = "192.168.4.1", port: UInt16 = 1456,
         onData: @escaping (BoatData) -> Void,
         onStatus: @escaping (String) -> Void) {
        self.host = NWEndpoint.Host(host)
        self.port = NWEndpoint.Port(rawValue: port)!
        self.onData = onData
        self.onStatus = onStatus
    }

    func start() {
        running = true
        connect()
    }

    func stop() {
        running = false
        conn?.cancel()
        conn = nil
    }

    private func connect() {
        guard running else { return }
        let c = NWConnection(host: host, port: port, using: .tcp)
        conn = c
        c.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.status("connected")
                self.receive()
            case .failed(let err):
                self.status("error: \(err.localizedDescription)")
                self.retry()
            case .cancelled:
                break
            case .waiting(let err):
                self.status("waiting: \(err.localizedDescription)")
            default:
                break
            }
        }
        c.start(queue: .global(qos: .userInitiated))
    }

    private func retry() {
        guard running else { return }
        conn?.cancel()
        DispatchQueue.global().asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.connect()
        }
    }

    private func receive() {
        conn?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] chunk, _, isComplete, err in
            guard let self else { return }
            if let chunk, !chunk.isEmpty {
                self.buffer.append(chunk)
                self.drainLines()
            }
            if let err {
                self.status("recv error: \(err.localizedDescription)")
                self.retry()
                return
            }
            if isComplete {
                self.retry()
                return
            }
            if self.running { self.receive() }
        }
    }

    private func drainLines() {
        // Split on newline, keep the trailing partial line in the buffer.
        while let nl = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer.subdata(in: buffer.startIndex..<nl)
            buffer.removeSubrange(buffer.startIndex...nl)
            if let line = String(data: lineData, encoding: .ascii) {
                if NMEAParser.apply(line, to: &data) {
                    let snapshot = data
                    DispatchQueue.main.async { self.onData(snapshot) }
                }
            }
        }
    }

    private func status(_ s: String) {
        DispatchQueue.main.async { self.onStatus(s) }
    }
}
