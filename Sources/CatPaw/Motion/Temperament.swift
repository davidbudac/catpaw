import Foundation

/// Same choreography, different physics.
enum Temperament: String, CaseIterable, Identifiable {
    case feline, arcade, toon

    var id: String { rawValue }

    var title: String {
        switch self {
        case .feline: "Gentle"
        case .arcade: "Snappy"
        case .toon: "Bouncy"
        }
    }

    /// Multiplies how long everything takes.
    var pace: Double {
        switch self {
        case .feline: 1
        case .arcade: 0.76
        case .toon: 0.95
        }
    }

    private var dampingScale: Double {
        switch self {
        case .feline: 1
        case .arcade: 1.05
        case .toon: 0.62
        }
    }

    /// How strongly speed stretches the paw.
    var elasticity: Double {
        switch self {
        case .feline: 1
        case .arcade: 0.7
        case .toon: 2.2
        }
    }

    func tune(_ spring: Spring) -> Spring {
        Spring(response: spring.response * pace, damping: spring.damping * dampingScale)
    }
}
