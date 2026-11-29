import Foundation

nonisolated struct ContainerRecord: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let collectionId: String
    let collectionName: String
    let name: String
    let cpu: Double
    let memory: Double
    let net: Double?
    let health: ContainerHealth?
    let status: String
    let image: String?
    let system: String
    var updatable: Bool? = nil
    let updated: Int64

    var updatedDate: Date {
        Date(timeIntervalSince1970: Double(updated) / 1000.0)
    }

    var runtimeState: ContainerRuntimeState {
        ContainerRuntimeState(status: status)
    }
}

/// Container counts for one system. Beszel keeps a stopped container's record with its last
/// "Up …" status and simply stops updating it, so running is judged by how recently a record
/// was updated relative to the system's newest record, not by the status text alone.
nonisolated struct ContainerSummary: Equatable, Sendable {
    /// Agents report about once a minute; a record older than this behind the newest one has stopped.
    static let staleAfterMilliseconds: Int64 = 120_000

    let total: Int
    let running: Int
    let unhealthy: Int

    init(records: [ContainerRecord]) {
        let newest = records.map(\.updated).max() ?? 0
        let running = records.filter {
            $0.runtimeState != .stopped && newest - $0.updated <= Self.staleAfterMilliseconds
        }
        total = records.count
        self.running = running.count
        unhealthy = running.filter { $0.health == .unhealthy }.count
    }
}

nonisolated enum ContainerRuntimeState: Equatable, Sendable {
    case running
    case stopped
    case unknown

    init(status: String) {
        let normalizedStatus = status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard let leadingToken = normalizedStatus
            .split(whereSeparator: { $0.isWhitespace })
            .first
        else {
            self = .unknown
            return
        }

        switch String(leadingToken) {
        case "running", "up":
            self = .running
        case "created", "dead", "exited", "stopped":
            self = .stopped
        default:
            self = .unknown
        }
    }
}

nonisolated enum ContainerHealth: Int, Codable, Hashable, Sendable {
    case none = 0
    case starting = 1
    case healthy = 2
    case unhealthy = 3

    var displayTextKey: String {
        switch self {
        case .none: return "container.health.none"
        case .starting: return "container.health.starting"
        case .healthy: return "container.health.healthy"
        case .unhealthy: return "container.health.unhealthy"
        }
    }

    var displayText: String {
        String(localized: String.LocalizationValue(displayTextKey))
    }

    var color: String {
        switch self {
        case .none: return "secondary"
        case .starting: return "orange"
        case .healthy: return "green"
        case .unhealthy: return "red"
        }
    }
}
