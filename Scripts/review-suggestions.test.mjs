import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../Sources/CherryPickerServer/ReviewSuggestionsWeb.swift', import.meta.url), 'utf8');
const script = source.split('static let script = #"""')[1].split('"""#')[0];
const state = { cards: [
  { id: 'check', benefits: [{ id: 'coffee', shortLabel: '커피' }] },
  { id: 'plus', benefits: [{ id: 'pay', shortLabel: '간편결제' }] },
] };
const context = vm.createContext({ state, won: n => n.toLocaleString('ko-KR') + '원' });
vm.runInContext(script, context);
const { hasFullSuggestion, suggestionLabel, suggestionReason, suggestionReviewItems } = context;

function row(id, cardId, reviewSuggestion) {
  return { id, cardId, kind: 'approval', reviewStatus: 'unreviewed', parseStatus: 'parsed', reviewSuggestion };
}

const small = row('A', 'check', {
  performance: 'included', benefitIds: [], reason: 'belowMinimum', minimumAmount: 5000,
});
const repeat = row('B', 'plus', {
  performance: 'included', benefitIds: ['pay'], reason: 'pastReviews', historyCount: 3,
});
const excluded = row('C', 'plus', {
  performance: 'excluded', benefitIds: [], reason: 'excludedFromBoth',
});

test('a partial recommendation never becomes a no-benefit confirmation', () => {
  const partial = row('D', 'plus', { performance: 'included', reason: 'checkPayment' });
  assert.equal(hasFullSuggestion(partial), false);
  assert.equal(suggestionLabel(partial), '실적 인정 추천');
  assert.match(suggestionReason(partial), /간편결제/);
  assert.doesNotMatch(suggestionLabel(partial), /혜택 없음/);
  assert.throws(() => suggestionReviewItems([small, partial]));
  assert.equal(hasFullSuggestion(small), true);
  assert.equal(hasFullSuggestion({ ...small, cardId: 'unknown' }), false);
  assert.equal(suggestionLabel(small), '실적 인정 · 혜택 없음');
  assert.match(suggestionReason(small), /5,000원 미만/);
});

test('selection keeps each card’s own performance and benefits and never excludes an entire transaction', () => {
  assert.match(suggestionReason(repeat), /3건 일치/);
  assert.equal(suggestionLabel(repeat), '실적 인정 · 간편결제');
  assert.equal(suggestionLabel(excluded), '실적 제외 · 혜택 없음');
  const selected = suggestionReviewItems([repeat, excluded]);
  assert.deepEqual(JSON.parse(JSON.stringify(selected)), [
    { id: 'B', aggregationExcluded: false, review: { performance: 'included', benefitIds: ['pay'], memo: '' } },
    { id: 'C', aggregationExcluded: false, review: { performance: 'excluded', benefitIds: [], memo: '' } },
  ]);
});

test('manual, completed, unaffiliated and invalid items stay outside the suggested batch', () => {
  for (const changes of [
    { kind: 'cancellation' }, { parseStatus: 'failed' }, { cardId: null },
    { cardId: 'check' }, { reviewStatus: 'reviewed' }, { aggregationExcluded: true },
    { reviewSuggestion: undefined }, { reviewSuggestion: { benefitIds: [] } },
  ]) {
    const transaction = { ...repeat, ...changes };
    assert.equal(hasFullSuggestion(transaction), false);
    assert.throws(() => suggestionReviewItems([transaction]));
  }
});
