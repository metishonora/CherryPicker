import Foundation
import XCTest
import CherryPickerCore

final class TransactionReviewClassifierTests: XCTestCase {
    private let check = MGTheBetterCheckCardDefinition()
    private let hana = MGPlusSHanaCardDefinition()

    func testBenefitsHaveIndependentAmountThresholdsAndCardSpecificMerchantLists() throws {
        let mg = try XCTUnwrap(TransactionReviewClassifier(cardType: check))
        let plus = try XCTUnwrap(TransactionReviewClassifier(cardType: hana))
        XCTAssertNil(mg.suggestApproval(merchant: "  ", amount: 1_000))
        XCTAssertNil(mg.suggestApproval(merchant: "매장", amount: 0))
        let small = try XCTUnwrap(mg.suggestApproval(merchant: "스타벅스", amount: 4_999))
        XCTAssertEqual(small.performance, .included)
        XCTAssertEqual(small.benefitIds, [])
        XCTAssertEqual(small.reason, .belowMinimum)
        XCTAssertEqual(small.minimumAmount, 5_000)
        XCTAssertEqual(mg.suggestApproval(merchant: "스타벅스", amount: 5_000)?.benefitIds, [check.benefits[2].id])
        XCTAssertEqual(mg.suggestApproval(merchant: "메가MGC커피 합성점", amount: 5_100)?.benefitIds, [check.benefits[2].id])
        XCTAssertEqual(mg.suggestApproval(merchant: "쿠팡", amount: 10_000)?.benefitIds, [check.benefits[1].id])
        XCTAssertNil(mg.suggestApproval(merchant: "쿠팡", amount: 9_999)?.benefitIds)
        XCTAssertEqual(plus.suggestApproval(merchant: "일반 식당", amount: 9_999)?.minimumAmount, 10_000)
        XCTAssertEqual(plus.suggestApproval(merchant: "네이버페이", amount: 10_000)?.reason, .checkPayment)
        XCTAssertEqual(plus.suggestApproval(merchant: "스타벅스", amount: 5_000)?.benefitIds, [])
    }

    func testKnownExclusionsDoNotConflatePerformanceAndBenefits() throws {
        let mg = try XCTUnwrap(TransactionReviewClassifier(cardType: check))
        let plus = try XCTUnwrap(TransactionReviewClassifier(cardType: hana))
        let mgTax = try XCTUnwrap(mg.suggestApproval(merchant: "지방세 납부", amount: 12_000))
        let plusTax = try XCTUnwrap(plus.suggestApproval(merchant: "지방세", amount: 12_000))
        XCTAssertEqual(mgTax.performance, .included)
        XCTAssertEqual(mgTax.benefitIds, [])
        XCTAssertEqual(plusTax.performance, .excluded)
        XCTAssertEqual(plusTax.benefitIds, [])
        XCTAssertEqual(mg.suggestApproval(merchant: "후불교통", amount: 4_000)?.performance, .excluded)
        let utilities = try XCTUnwrap(plus.suggestApproval(merchant: "아파트관리비", amount: 70_000))
        XCTAssertEqual(utilities.performance, .excluded)
        XCTAssertNil(utilities.benefitIds)
        XCTAssertFalse(utilities.isComplete)
        XCTAssertEqual(plus.suggestApproval(merchant: "무이자할부", amount: 70_000)?.performance, .included)
        XCTAssertEqual(plus.suggestApproval(merchant: "지방세무회계", amount: 3_000)?.reason, .checkExclusions)
    }

    func testUnknownMerchantPaymentChannelAndSubscriptionAreNotNoBenefit() throws {
        let mg = try XCTUnwrap(TransactionReviewClassifier(cardType: check))
        let plus = try XCTUnwrap(TransactionReviewClassifier(cardType: hana))
        for merchant in ["넷플릭스", "Ｎｅｔｆｌｉｘ", "쿠팡와우멤버십", "Google", "티빙", "디즈니플러스"] {
            let result = try XCTUnwrap(plus.suggestApproval(merchant: merchant, amount: 4_900))
            XCTAssertEqual(result.reason, .checkRecurring)
            XCTAssertNil(result.benefitIds)
        }
        XCTAssertEqual(mg.suggestApproval(merchant: "스타벅스 공항점", amount: 5_000)?.reason, .checkLocation)
        XCTAssertEqual(mg.suggestApproval(merchant: "스타벅스 선불카드 충전", amount: 15_000)?.reason, .checkExclusions)
        XCTAssertNil(mg.suggestApproval(merchant: "쿠팡와우멤버십", amount: 11_000)?.benefitIds)
        XCTAssertNil(plus.suggestApproval(merchant: "선물하기_가상", amount: 2_000)?.benefitIds)
        XCTAssertNil(plus.suggestApproval(merchant: "일반 상점", amount: 10_000)?.benefitIds)
    }

    func testThreeMatchingConfirmationsAreNeededAndNormalizationPreservesBranches() throws {
        var classifier = try XCTUnwrap(TransactionReviewClassifier(cardType: hana))
        let pay = hana.benefits[0].id
        for merchant in ["ABC 1호점", "abc 1호점"] {
            classifier.recordApproval(merchant: merchant, amount: 12_000, performance: .included, benefitIDs: [pay])
        }
        let sample = "ABC1호점"
        XCTAssertNil(classifier.suggestApproval(merchant: sample, amount: 18_000)?.benefitIds)
        classifier.recordApproval(merchant: "ＡＢＣ　1호점", amount: 10_000, performance: .included, benefitIDs: [pay])
        let suggestion = try XCTUnwrap(classifier.suggestApproval(merchant: sample, amount: 18_000))
        XCTAssertEqual(suggestion.reason, .pastReviews)
        XCTAssertEqual(suggestion.historyCount, 3)
        XCTAssertEqual(suggestion.benefitIds, [pay])
        XCTAssertNil(classifier.suggestApproval(merchant: "ABC 2호점", amount: 18_000)?.benefitIds)
        XCTAssertEqual(classifier.suggestApproval(merchant: sample, amount: 9_999)?.benefitIds, [])
        classifier.recordApproval(merchant: sample, amount: 27_000, performance: .included, benefitIDs: [])
        let mixed = try XCTUnwrap(classifier.suggestApproval(merchant: sample, amount: 15_000))
        XCTAssertEqual(mixed.reason, .conflictingReviews)
        XCTAssertEqual(mixed.performance, .included)
        XCTAssertNil(mixed.benefitIds)
        XCTAssertFalse(mixed.isComplete)
        classifier.recordApproval(merchant: sample, amount: 11_000, performance: .excluded, benefitIDs: [])
        XCTAssertNil(classifier.suggestApproval(merchant: sample, amount: 15_000)?.performance)
    }

    func testPersonalExceptionsAndIncompatibleBenefitsBlockGrouping() throws {
        var classifier = try XCTUnwrap(TransactionReviewClassifier(cardType: check))
        classifier.recordApproval(merchant: "가게", amount: 1_000, performance: .excluded, benefitIDs: [])
        classifier.recordApproval(merchant: "집계예외", amount: 1_000, performance: nil, benefitIDs: [])
        classifier.recordApproval(merchant: "쿠팡", amount: 12_000, performance: .included, benefitIDs: [])
        for (merchant, amount) in [("가게", 1_100), ("집계예외", 1_100), ("쿠팡", 13_000)] {
            XCTAssertEqual(classifier.suggestApproval(merchant: merchant, amount: amount)?.reason, .conflictingReviews)
        }
        for _ in 0..<3 {
            classifier.recordApproval(merchant: "금액미달", amount: 6_000, performance: .included, benefitIDs: [check.benefits[1].id])
            classifier.recordApproval(merchant: "다른카드", amount: 14_000, performance: .included, benefitIDs: [hana.benefits[0].id])
            classifier.recordApproval(merchant: "복수혜택", amount: 14_000, performance: .included,
                                      benefitIDs: [check.benefits[2].id, check.benefits[0].id])
        }
        XCTAssertNil(classifier.suggestApproval(merchant: "금액미달", amount: 6_300)?.benefitIds)
        XCTAssertNil(classifier.suggestApproval(merchant: "다른카드", amount: 14_900)?.benefitIds)
        XCTAssertEqual(classifier.suggestApproval(merchant: "복수혜택", amount: 12_000)?.benefitIds,
                       [check.benefits[0].id, check.benefits[2].id])
    }
}
