import Foundation

public enum PerformanceDecision: String, Codable, Equatable, Sendable {
    case included
    case excluded
}

/// A partial suggestion still needs manual review. An empty benefit list means
/// "no benefits", whereas nil means the benefit decision is unknown.
public struct ReviewSuggestion: Equatable, Codable, Sendable {
    public enum Reason: String, Codable, Sendable {
        case belowMinimum, pastReviews, eligibleMerchant, excludedFromBoth, benefitExclusion
        case performanceExclusion, checkPayment, checkRecurring, checkLocation, checkExclusions
        case conflictingReviews, checkMerchant
    }

    public let performance: PerformanceDecision?
    public let benefitIds: [UUID]?
    public let reason: Reason
    public let historyCount: Int?
    public let minimumAmount: Int?

    public var isComplete: Bool { performance != nil && benefitIds != nil }

    fileprivate init(
        _ reason: Reason,
        performance: PerformanceDecision? = nil,
        benefits: [UUID]? = nil,
        historyCount: Int? = nil,
        minimumAmount: Int? = nil
    ) {
        self.reason = reason
        self.performance = performance
        self.benefitIds = benefits
        self.historyCount = historyCount
        self.minimumAmount = minimumAmount
    }
}

/// Machine-readable evidence supplied by a card definition. Only an exact
/// exclusion label can decide a review. Embedded words are reasons to ask.
public struct CardReviewRules: Sendable {
    let excludedFromBoth: [String]
    var excludedFromPerformance: [String] = []
    let excludedFromBenefits: [String]
    let checkExclusions: [String]
    var checkRecurring: [String] = []
    var merchantAliases: [String: [String]] = [:]
    var checkLocation: [String] = []
}

/// One instance per owned card. No message text, memo, account balance or
/// calculated benefit amount is needed to derive a recommendation.
public struct TransactionReviewClassifier: Sendable {
    private struct Key: Hashable {
        let merchant: String
        let amountBand: Int
    }

    private struct History {
        var count = 0
        var performance: PerformanceDecision?
        var benefits: Set<UUID>?
        var hasOmission = false

        mutating func add(performance: PerformanceDecision?, benefitIDs: Set<UUID>) {
            if performance == nil { hasOmission = true }
            if count == 0 {
                self.performance = performance
                benefits = benefitIDs
            } else {
                if self.performance != performance { self.performance = nil }
                if benefits != benefitIDs { benefits = nil }
            }
            count += 1
        }
    }

    private let rules: CardReviewRules
    private let benefits: [CardTypeBenefitDefinition]
    private let thresholds: [Int]
    private let riskWords: [String]
    private let recurringWords: [String]
    private var history: [Key: History] = [:]

    public init?(cardType: any CardTypeDefining) {
        guard let rules = cardType.reviewRules else { return nil }
        self.rules = rules
        benefits = cardType.benefits
        thresholds = Set(benefits.filter { !$0.recurringPaymentOnly }
            .map(\.minimumTransactionAmount)).sorted()
        let exclusions = rules.excludedFromBoth + rules.excludedFromPerformance
            + rules.excludedFromBenefits + rules.checkExclusions
        riskWords = (exclusions + ["기프트", "상품권", "선불", "후불", "충전", "선물하기", "등록금"])
            .map(Self.normalize)
        let subscriptions = benefits.filter(\.recurringPaymentOnly).flatMap(\.eligibleMerchants)
        recurringWords = (subscriptions + rules.checkRecurring).map(Self.normalize)
    }

    /// A previous aggregation exclusion vetoes automatic grouping for this
    /// key. It is never learned as a performance exclusion.
    public mutating func recordApproval(
        merchant: String, amount: Int, performance: PerformanceDecision?, benefitIDs: Set<UUID>
    ) {
        guard let key = key(merchant: merchant, amount: amount) else { return }
        history[key, default: History()].add(performance: performance, benefitIDs: benefitIDs)
    }

    public func suggestApproval(merchant: String, amount: Int) -> ReviewSuggestion? {
        guard let key = key(merchant: merchant, amount: amount) else { return nil }
        let name = key.merchant
        let prior = history[key]
        if let prior, prior.hasOmission || prior.performance == nil || prior.benefits == nil {
            return ReviewSuggestion(
                .conflictingReviews, performance: prior.hasOmission ? nil : prior.performance,
                historyCount: prior.count
            )
        }

        // Respect both axes of the card policy. A performance exclusion alone
        // cannot establish that a transaction earned no benefits.
        let label = name.hasSuffix("납부") ? String(name.dropLast(2)) : name
        let policy: ReviewSuggestion?
        if rules.excludedFromBoth.contains(label) {
            policy = ReviewSuggestion(.excludedFromBoth, performance: .excluded, benefits: [])
        } else if rules.excludedFromBenefits.contains(label) {
            policy = ReviewSuggestion(.benefitExclusion, performance: .included, benefits: [])
        } else if rules.excludedFromPerformance.contains(label) {
            policy = ReviewSuggestion(
                .performanceExclusion, performance: .excluded,
                benefits: amount < (thresholds.first ?? 0) ? [] : nil
            )
        } else {
            policy = nil
        }
        if let policy { return checked(policy, against: prior) }

        if riskWords.contains(where: name.contains) {
            return ReviewSuggestion(.checkExclusions)
        }
        if recurringWords.contains(where: name.contains) {
            return ReviewSuggestion(.checkRecurring, performance: prior?.performance ?? .included)
        }

        let eligible = benefits.filter { !$0.recurringPaymentOnly && amount >= $0.minimumTransactionAmount }
        if eligible.isEmpty, let minimum = thresholds.first, amount < minimum {
            return checked(ReviewSuggestion(
                .belowMinimum, performance: .included, benefits: [], minimumAmount: minimum
            ), against: prior)
        }

        let matches = eligible.filter { benefit in
            benefit.eligibleMerchants.contains { brand in
                ([brand] + (rules.merchantAliases[brand] ?? [])).contains { alias in
                    let prefix = Self.normalize(alias)
                    return name == prefix || (name.hasPrefix(prefix) && name.hasSuffix("점"))
                }
            }
        }
        if matches.contains(where: { !$0.exclusionNotes.isEmpty }),
           rules.checkLocation.contains(where: name.contains) {
            return ReviewSuggestion(.checkLocation, performance: prior?.performance ?? .included)
        }
        if matches.count > 1 {
            return ReviewSuggestion(.checkMerchant, performance: prior?.performance)
        }

        if let prior, prior.count >= 3, let chosen = prior.benefits,
           let performance = prior.performance {
            let ids = eligible.map(\.id).filter(chosen.contains)
            guard ids.count == chosen.count else {
                return ReviewSuggestion(.conflictingReviews, performance: performance, historyCount: prior.count)
            }
            return ReviewSuggestion(.pastReviews, performance: performance, benefits: ids, historyCount: prior.count)
        }

        if let matched = matches.first, !matched.requiresPaymentMethod {
            return checked(ReviewSuggestion(
                .eligibleMerchant, performance: .included, benefits: [matched.id],
                minimumAmount: matched.minimumTransactionAmount
            ), against: prior)
        }
        let checkPayment = eligible.contains(where: \.requiresPaymentMethod)
        return ReviewSuggestion(
            checkPayment ? .checkPayment : .checkMerchant, performance: prior?.performance ?? .included
        )
    }

    private func checked(_ suggestion: ReviewSuggestion, against previous: History?) -> ReviewSuggestion {
        guard let previous else { return suggestion }
        guard previous.performance == suggestion.performance,
              suggestion.benefitIds.map(Set.init) == previous.benefits else {
            return ReviewSuggestion(.conflictingReviews, historyCount: previous.count)
        }
        return suggestion
    }

    private func key(merchant: String, amount: Int) -> Key? {
        let name = Self.normalize(merchant)
        guard amount > 0, name.contains(where: { $0.isLetter || $0.isNumber }) else { return nil }
        return Key(merchant: name, amountBand: thresholds.last(where: { $0 <= amount }) ?? 0)
    }

    private static func normalize(_ value: String) -> String {
        value.precomposedStringWithCompatibilityMapping.lowercased().filter { !$0.isWhitespace }
    }
}
