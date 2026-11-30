import Foundation
import Network
import Observation

/// Watches connectivity and calls `onReconnect` when the network comes back,
/// so the outbox is flushed without the user doing anything.
@MainActor
@Observable
final class NetworkMonitor {
    private(set) var isOnline = true

    @ObservationIgnored var onReconnect: (() -> Void)?
    @ObservationIgnored private let monitor = NWPathMonitor()

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.update(online: online) }
        }
        monitor.start(queue: DispatchQueue(label: "aura.network-monitor"))
    }

    private func update(online: Bool) {
        let cameBack = online && !isOnline
        isOnline = online
        if cameBack { onReconnect?() }
    }
}
