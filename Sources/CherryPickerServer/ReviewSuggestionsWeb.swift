/// Presentation of the server's suggestions. The browser never infers
/// eligibility from display text or writes a review until the user confirms.
enum ReviewSuggestionsWeb {
    static let styles = #"""
    .cp-suggestions {
      padding: 18px 20px; background: var(--cp-soft); border-radius: 18px; margin-bottom: 24px;
    }
    .cp-suggestions-head, .cp-suggestion-total {
      display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 6px 12px;
    }
    .cp-suggestions-head h2, .cp-inbox-title { margin: 0; font-size: 18px; line-height: 1.4; }
    .cp-suggestions-head { padding-bottom: 12px; margin-bottom: 12px; border-bottom: 1px solid var(--cp-line); }
    .cp-suggestion-total { color: var(--cp-subtle); font-size: 15px; }
    .cp-suggestion-total + .cp-suggestion-total { margin-top: 6px; }
    .cp-suggestion-total strong { color: var(--cp-text); font-variant-numeric: tabular-nums; }
    .cp-suggestions-head button, #suggestion-save { min-height: 44px; }
    .cp-inbox-title + #inbox-select-toggle { margin-left: auto; }
    #inbox-list .cp-inbox-title { padding: 30px 0 12px; border-bottom: 1px solid var(--cp-line); }
    .cp-hint {
      grid-column: 1 / -1; display: flex; align-items: baseline; flex-wrap: wrap; gap: 2px 8px;
      color: var(--cp-subtle); font-size: 14px; word-break: keep-all; overflow-wrap: anywhere;
    }
    .cp-hint strong { font-weight: 650; color: var(--cp-text); }
    .is-selecting .cp-hint { grid-column: 2 / -1; }
    #detail-suggestion { margin: -4px 0 18px; padding: 14px 16px; border-radius: 14px; background: var(--cp-soft); }
    #detail-suggestion strong { flex-basis: 100%; }
    #inbox-feedback { color: var(--cp-danger); font-size: 15px; margin: 0 0 16px; }
    #inbox-heading:focus { outline: none; }
    #inbox-list .cp-row { scroll-margin-block: 140px 96px; }
    #bulk-bar { flex-wrap: wrap; }
    #suggestion-save:disabled { opacity: .55; }
    @media (max-width: 360px) {
      .cp-suggestions { padding: 14px; }
      .cp-suggestions-head h2 { font-size: 17px; }
      .cp-suggestions-head button { padding-inline: 12px; }
      #inbox-list .cp-row { column-gap: 10px; }
    }
    """#

    static let summary = #"""
    <section id="suggestion-summary" class="cp-suggestions" aria-labelledby="suggestion-title" hidden>
      <div class="cp-suggestions-head">
        <h2 id="suggestion-title">자동 분류 <span id="suggestion-count"></span></h2>
        <button id="suggestion-open" type="button" class="cp-button cp-button-primary cp-button-compact">검토하기</button>
      </div>
      <div id="suggestion-totals"></div>
    </section>
    <p id="inbox-feedback" role="alert" hidden></p>
    """#

    static let script = #"""
    function hasFullSuggestion(transaction) {
      const suggestion = transaction.reviewSuggestion;
      const card = state.cards.find(c => c.id === transaction.cardId);
      return transaction.reviewStatus === 'unreviewed' && transaction.kind === 'approval'
        && transaction.parseStatus === 'parsed' && !!card && !transaction.aggregationExcluded
        && ['included', 'excluded'].includes(suggestion?.performance) && Array.isArray(suggestion.benefitIds)
        && suggestion.benefitIds.every(id => card.benefits.some(b => b.id === id));
    }

    function suggestionLabel(transaction) {
      const suggestion = transaction.reviewSuggestion;
      if (!suggestion?.performance) return '';
      const performance = suggestion.performance === 'included' ? '실적 인정' : '실적 제외';
      if (!hasFullSuggestion(transaction)) return `${performance} 추천`;
      const benefits = state.cards.find(c => c.id === transaction.cardId).benefits;
      const labels = benefits.filter(b => suggestion.benefitIds.includes(b.id)).map(b => b.shortLabel);
      return `${performance} · ${labels.join(' · ') || '혜택 없음'}`;
    }

    function suggestionReason(transaction) {
      if (transaction.parseStatus !== 'parsed') return '문자 내용 확인';
      if (!transaction.cardId) return '카드 미배정';
      if (transaction.kind === 'cancellation') return '실적·혜택 차감 여부 확인';
      const suggestion = transaction.reviewSuggestion;
      if (!suggestion) return '';
      switch (suggestion.reason) {
        case 'belowMinimum': return `최소 결제금액 ${won(suggestion.minimumAmount)} 미만`;
        case 'pastReviews': return `같은 가맹점·금액 구간 ${suggestion.historyCount}건 일치`;
        case 'eligibleMerchant': return `대상 가맹점 · ${won(suggestion.minimumAmount)} 이상`;
        case 'excludedFromBoth': return '실적·혜택 제외 항목';
        case 'benefitExclusion': return '혜택 제외 항목';
        case 'performanceExclusion': return hasFullSuggestion(transaction) ? '실적 제외 항목' : '혜택 적용 여부 확인';
        case 'checkPayment': return '간편결제 여부 확인';
        case 'checkRecurring': return '월 정기결제 여부 확인';
        case 'checkLocation': return '입점 매장 여부 확인';
        case 'checkExclusions': return '제외 조건 확인';
        case 'conflictingReviews': return '이전 판정과 일치하지 않음';
        case 'checkMerchant': return '혜택 대상 가맹점 확인';
        default: return '';
      }
    }

    function renderSuggestionHint(element, transaction, detail = false) {
      element.replaceChildren();
      element.hidden = transaction.reviewStatus !== 'unreviewed';
      if (element.hidden) return;
      const label = suggestionLabel(transaction);
      const reason = suggestionReason(transaction);
      if (label) {
        const decision = document.createElement('strong');
        decision.textContent = detail && hasFullSuggestion(transaction) ? `추천 · ${label}` : label;
        element.append(decision);
      }
      if (reason) {
        const evidence = document.createElement('span');
        evidence.textContent = reason;
        element.append(evidence);
      }
      element.hidden = !label && !reason;
    }

    function renderSuggestionSummary(suggested) {
      const panel = $('#suggestion-summary');
      panel.hidden = state.selecting || !suggested.length;
      if (panel.hidden) return;
      $('#suggestion-count').textContent = `${suggested.length}건`;
      const counts = new Map();
      suggested.forEach(transaction => {
        const label = suggestionLabel(transaction);
        counts.set(label, (counts.get(label) || 0) + 1);
      });
      $('#suggestion-totals').replaceChildren(...[...counts].sort((a, b) => b[1] - a[1]).map(([label, count]) => {
        const row = document.createElement('div'); row.className = 'cp-suggestion-total';
        const title = document.createElement('span'); title.textContent = label;
        const value = document.createElement('strong'); value.textContent = `${count}건`;
        row.append(title, value);
        return row;
      }));
    }

    function suggestionReviewItems(transactions) {
      if (!transactions.every(hasFullSuggestion)) throw new Error('목록을 새로고침하고 다시 선택해 주세요.');
      return transactions.map(({ id, memo, reviewSuggestion }) => ({
        id, aggregationExcluded: false,
        review: { performance: reviewSuggestion.performance, benefitIds: reviewSuggestion.benefitIds, memo: memo || '' }
      }));
    }
    """#
}
