import Foundation

enum ProductWebPage {
    static func render(
        transactions: [SafeTransaction],
        receipts: [SafeEventReceipt]
    ) -> String {
        let parseStatuses = transactions.map { "parseStatus: \($0.parseStatus.rawValue) summary" }
        let syncResults = receipts.map {
            "syncResult: \($0.disposition?.rawValue ?? $0.status.rawValue)"
        }
        let diagnostics = htmlEscape((parseStatuses + syncResults).joined(separator: " · "))

        return #"""
        <!doctype html>
        <html lang="ko">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>CherryPicker</title>
          <style>
            :root {
              color-scheme: light dark;
              --cp-bg: light-dark(#f7f8fa, #101214);
              --cp-surface: light-dark(#ffffff, #171a1d);
              --cp-soft: light-dark(#f2f4f6, #202428);
              --cp-text: light-dark(#191f28, #f2f4f6);
              --cp-subtle: light-dark(#4e5968, #b0b8c1);
              --cp-muted: light-dark(#8b95a1, #8b95a1);
              --cp-line: light-dark(#e5e8eb, #2d3339);
              --cp-accent: light-dark(#e94d79, #ff7895);
              --cp-accent-soft: light-dark(#fff0f4, #3a2028);
              --cp-track: light-dark(#e5e8eb, #333a43);
              --cp-danger: light-dark(#d52f4c, #ff7990);
              --cp-warning: light-dark(#946200, #e8ba64);
              --cp-negative: light-dark(#a53b53, #ff8da6);
            }

            * { box-sizing: border-box; }
            body {
              margin: 0;
              background: var(--cp-bg);
              color: var(--cp-text);
              font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
              font-size: 16px;
              line-height: 1.5;
            }
            button, input, select, textarea { font: inherit; color: inherit; }
            button { cursor: pointer; touch-action: manipulation; }
            [hidden] { display: none !important; }
            .cp-shell { width: min(100%, 760px); margin: 0 auto; min-height: 100vh; background: var(--cp-surface); }
            .cp-shell[data-card-theme="per-benefit"] {
              --cp-accent: light-dark(#0b8f82, #5dd6c5);
              --cp-accent-soft: light-dark(#e8f7f4, #173631);
            }
            .cp-header {
              display: flex; gap: 16px; align-items: center; justify-content: space-between;
              padding: 20px 24px 14px; border-bottom: 1px solid var(--cp-line);
              position: sticky; top: 0; z-index: 10; background: color-mix(in srgb, var(--cp-surface) 94%, transparent);
              backdrop-filter: blur(16px);
            }
            .cp-brand { display: grid; gap: 1px; }
            .cp-brand strong { font-size: 20px; font-weight: 700; }
            .cp-brand span { color: var(--cp-muted); font-size: 13px; }
            .cp-card-select {
              min-width: 220px; max-width: 58%; padding: 10px 34px 10px 12px;
              border: 0; border-radius: 12px; background: var(--cp-soft); font-size: 16px;
              box-shadow: inset 3px 0 0 var(--cp-accent);
            }
            .cp-nav {
              display: flex; gap: 4px; overflow-x: auto; padding: 10px 12px;
              border-bottom: 1px solid var(--cp-line); scrollbar-width: none;
            }
            .cp-nav button {
              flex: 0 0 auto; padding: 10px 12px; border: 0; border-radius: 12px;
              color: var(--cp-muted); background: transparent; font-weight: 650;
            }
            .cp-nav button[aria-current="page"] { color: var(--cp-accent); background: var(--cp-accent-soft); }
            .cp-main { padding: 34px 24px 110px; }
            .cp-heading { margin-bottom: 28px; }
            .cp-heading h1 { margin: 0; font-size: clamp(26px, 6vw, 34px); line-height: 1.25; letter-spacing: -0.04em; }
            .cp-heading p { margin: 10px 0 0; color: var(--cp-subtle); }
            .cp-accent { color: var(--cp-accent); }
            .cp-period-wrap { position: relative; margin-bottom: 18px; }
            .cp-period {
              display: grid; grid-template-columns: 44px minmax(0, 1fr) 44px; align-items: center;
              gap: 10px; padding: 8px; border-radius: 16px; background: var(--cp-soft);
            }
            .cp-period > button { min-height: 44px; border: 0; border-radius: 12px; background: var(--cp-surface); }
            .cp-period > button:not(.cp-period-trigger) { width: 44px; font-size: 25px; line-height: 1; }
            .cp-period button:disabled { cursor: default; opacity: .34; }
            .cp-period-trigger { display: flex; align-items: center; justify-content: center; gap: 7px; padding: 0 14px; }
            .cp-period-trigger strong { font-size: 18px; }
            .cp-period-trigger span { color: var(--cp-muted); transition: transform .16s ease; }
            .cp-period-trigger[aria-expanded="true"] span { transform: rotate(180deg); }
            .cp-period-trigger:focus-visible, .cp-picker-head button:focus-visible, .cp-month-grid button:focus-visible {
              outline: 3px solid color-mix(in srgb, var(--cp-accent) 34%, transparent); outline-offset: 2px;
            }
            .cp-month-picker {
              position: absolute; top: calc(100% + 8px); left: 50%; z-index: 30;
              width: min(360px, calc(100vw - 36px)); translate: -50% 0; padding: 18px;
              border: 1px solid var(--cp-line); border-radius: 20px; background: var(--cp-surface);
              box-shadow: 0 18px 50px color-mix(in srgb, #000 22%, transparent);
            }
            .cp-picker-head { display: grid; grid-template-columns: 40px 1fr 40px; align-items: center; gap: 8px; }
            .cp-picker-head strong { text-align: center; font-size: 19px; }
            .cp-picker-head button { width: 40px; height: 40px; border: 0; border-radius: 11px; background: var(--cp-soft); font-size: 22px; line-height: 1; }
            .cp-picker-head button:disabled { cursor: default; opacity: .34; }
            .cp-month-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin-top: 16px; }
            .cp-month-grid button { min-height: 45px; border: 0; border-radius: 12px; background: transparent; font-weight: 650; }
            .cp-month-grid button:hover:not(:disabled) { background: var(--cp-soft); }
            .cp-month-grid button[aria-pressed="true"] { color: var(--cp-accent); background: var(--cp-accent-soft); font-weight: 800; }
            .cp-month-grid button:disabled { cursor: default; color: var(--cp-muted); opacity: .38; }
            .cp-list { border-top: 1px solid var(--cp-line); }
            .cp-row {
              width: 100%; display: grid; grid-template-columns: minmax(0, 1fr) auto;
              gap: 8px 18px; padding: 19px 2px; border: 0; border-bottom: 1px solid var(--cp-line);
              text-align: left; background: transparent;
            }
            .cp-row-main, .cp-row-side { display: grid; gap: 4px; }
            .cp-row-main { min-width: 0; }
            .cp-row-card, .cp-row-meta { color: var(--cp-muted); font-size: 13px; }
            .cp-row-merchant { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-weight: 650; }
            .cp-row-side { justify-items: end; align-content: center; }
            .cp-row-amount { font-size: 18px; font-weight: 750; font-variant-numeric: tabular-nums; white-space: nowrap; }
            .cp-row-amount.is-cancellation { color: var(--cp-negative); }
            .cp-row-badges { grid-column: 1 / -1; display: flex; flex-wrap: wrap; gap: 6px; }
            .cp-row-badge { padding: 3px 8px; border-radius: 6px; background: var(--cp-soft); color: var(--cp-subtle); font-size: 12px; font-weight: 600; }
            .cp-status { color: var(--cp-subtle); font-size: 13px; }
            .cp-status.is-unconfirmed { color: var(--cp-warning); }
            .cp-empty, .cp-error { padding: 48px 0; color: var(--cp-subtle); text-align: center; }
            .cp-error { color: var(--cp-danger); }
            .cp-panel { padding: 22px; border-radius: 20px; background: var(--cp-soft); }
            .cp-panel + .cp-panel, .cp-section + .cp-section { margin-top: 18px; }
            .cp-panel h2, .cp-section h2 { margin: 0 0 18px; font-size: 18px; }
            .cp-panel-head { display: flex; align-items: baseline; justify-content: space-between; gap: 16px; margin-bottom: 22px; }
            .cp-panel-head h2 { margin: 0; }
            .cp-hero-label { margin: 0 0 6px; color: var(--cp-subtle); font-size: 14px; }
            .cp-hero-value { display: flex; align-items: baseline; flex-wrap: wrap; gap: 7px; }
            .cp-hero-value strong { font-size: clamp(30px, 8vw, 42px); line-height: 1.15; letter-spacing: -0.045em; font-variant-numeric: tabular-nums; }
            .cp-hero-value span { color: var(--cp-muted); font-weight: 650; }
            .cp-hero-value.is-negative strong { color: var(--cp-negative); }
            .cp-remaining { margin: 9px 0 0; color: var(--cp-subtle); }
            .cp-remaining strong { color: var(--cp-accent); }
            .cp-goal-meta {
              display: flex; justify-content: space-between; gap: 14px;
              margin-top: 8px; color: var(--cp-muted); font-size: 13px;
            }
            .cp-goal-meta span:last-child { font-variant-numeric: tabular-nums; white-space: nowrap; }
            .cp-breakdown { margin: 22px 0 0; padding: 0; border-top: 1px solid var(--cp-line); }
            .cp-breakdown > div { display: flex; justify-content: space-between; gap: 16px; padding-top: 14px; }
            .cp-breakdown dt { color: var(--cp-subtle); }
            .cp-breakdown dd { margin: 0; font-weight: 700; text-align: right; font-variant-numeric: tabular-nums; }
            .cp-unconfirmed { color: var(--cp-warning); }
            .cp-policy { margin-top: 22px; border-top: 1px solid var(--cp-line); }
            .cp-policy summary {
              display: flex; align-items: center; justify-content: space-between; gap: 16px;
              padding-top: 17px; cursor: pointer; list-style: none; font-weight: 700;
            }
            .cp-policy summary::-webkit-details-marker { display: none; }
            .cp-policy-summary-meta { display: flex; align-items: center; gap: 9px; color: var(--cp-muted); font-size: 13px; font-weight: 600; }
            .cp-policy-chevron { display: inline-block; font-size: 18px; line-height: 1; transition: transform .18s ease; }
            .cp-policy[open] .cp-policy-chevron { transform: rotate(180deg); }
            .cp-policy-list { margin: 14px 0 0; padding: 0; list-style: none; border-top: 1px solid var(--cp-line); }
            .cp-policy-list li { display: grid; grid-template-columns: 12px minmax(0, 1fr); gap: 8px; padding: 13px 0; color: var(--cp-subtle); }
            .cp-policy-list li + li { border-top: 1px solid var(--cp-line); }
            .cp-policy-list li::before { content: "·"; color: var(--cp-muted); font-weight: 800; }
            .cp-metric-label { display: flex; justify-content: space-between; gap: 16px; color: var(--cp-subtle); }
            .cp-metric-label span { min-width: 0; }
            .cp-metric-label strong { color: var(--cp-text); font-variant-numeric: tabular-nums; }
            .cp-progress { height: 12px; margin-top: 12px; overflow: hidden; border-radius: 999px; background: var(--cp-track); }
            .cp-progress span { display: block; height: 100%; width: 0; border-radius: inherit; background: var(--cp-accent); transition: width .18s ease; }
            .cp-benefit-summary { margin-top: 24px; padding-top: 24px; border-top: 1px solid var(--cp-line); }
            .cp-benefit-summary h3 { margin: 0; font-size: 16px; }
            .cp-benefit-list { margin-top: 14px; border-top: 1px solid var(--cp-line); }
            .cp-benefit-list .cp-benefit:first-child { padding-top: 17px; }
            .cp-benefit-progress + .cp-benefit-progress { margin-top: 20px; }
            .cp-benefit + .cp-benefit { margin-top: 24px; padding-top: 24px; border-top: 1px solid var(--cp-line); }
            .cp-benefit-name { color: var(--cp-text); font-size: 18px; font-weight: 750; line-height: 1.35; }
            .cp-benefit-terms { margin: 10px 0 0; color: var(--cp-subtle); font-size: 14px; white-space: pre-line; }
            .cp-filter { display: flex; gap: 8px; margin: 0 0 20px; overflow-x: auto; }
            .cp-filter button {
              flex: 0 0 auto; padding: 9px 14px; border: 0; border-radius: 999px;
              color: var(--cp-subtle); background: var(--cp-soft);
            }
            .cp-filter button[aria-pressed="true"] { color: var(--cp-accent); background: var(--cp-accent-soft); font-weight: 700; }
            .cp-facts { padding: 10px 0 34px; }
            .cp-facts-card { color: var(--cp-subtle); }
            .cp-facts-amount { margin: 10px 0 18px; font-size: clamp(38px, 10vw, 54px); font-weight: 760; letter-spacing: -0.05em; }
            .cp-facts-grid { display: grid; grid-template-columns: 90px minmax(0, 1fr); gap: 12px 16px; }
            .cp-facts-grid dt { color: var(--cp-muted); }
            .cp-facts-grid dd { margin: 0; text-align: right; }
            .cp-section { padding: 28px 0; border-top: 1px solid var(--cp-line); }
            .cp-section.is-disabled { opacity: .34; pointer-events: none; }
            .cp-choice-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
            .cp-choice { position: relative; }
            .cp-choice input { position: absolute; opacity: 0; }
            .cp-choice label {
              display: block; padding: 15px; border-radius: 14px; text-align: center;
              background: var(--cp-soft); border: 2px solid transparent;
            }
            .cp-choice input:checked + label { color: var(--cp-accent); border-color: var(--cp-accent); background: var(--cp-accent-soft); font-weight: 700; }
            .cp-check-row {
              display: grid; grid-template-columns: auto minmax(0,1fr); gap: 13px; align-items: start;
              padding: 16px; border-radius: 16px; background: var(--cp-soft);
            }
            .cp-check-row + .cp-check-row { margin-top: 10px; }
            .cp-check-row input { width: 22px; height: 22px; margin: 1px 0 0; accent-color: var(--cp-accent); }
            .cp-check-row label { font-weight: 650; }
            .cp-check-progress { grid-column: 2; margin-top: 8px; }
            .cp-detail-performance-panel { margin-top: 14px; }
            .cp-switch-row { display: flex; justify-content: space-between; gap: 18px; align-items: center; padding: 18px 0; }
            .cp-switch-row input { width: 24px; height: 24px; accent-color: var(--cp-accent); }
            .cp-field { display: grid; gap: 8px; margin-top: 18px; }
            .cp-field label { color: var(--cp-subtle); font-weight: 650; }
            .cp-field input, .cp-field textarea {
              width: 100%; min-height: 50px; padding: 13px 14px; border: 1px solid var(--cp-line);
              border-radius: 12px; background: var(--cp-soft); font-size: 16px;
            }
            .cp-field textarea { min-height: 100px; resize: vertical; }
            .cp-field input:focus-visible, .cp-button:focus-visible, .cp-card-select:focus-visible {
              outline: 3px solid color-mix(in srgb, var(--cp-accent) 34%, transparent); outline-offset: 2px;
            }
            .cp-field input[aria-invalid="true"] { border-color: var(--cp-danger); }
            .cp-field-help, .cp-field-error { margin: 0; font-size: 13px; }
            .cp-field-help { color: var(--cp-muted); }
            .cp-field-error { color: var(--cp-danger); }
            .cp-parse-details { margin-top: 20px; }
            .cp-parse-details summary { cursor: pointer; font-weight: 700; }
            .cp-received-message-label { margin: 18px 0 8px; font-weight: 700; }
            .cp-received-message {
              margin: 0; padding: 14px; border: 1px solid var(--cp-line); border-radius: 12px;
              background: var(--cp-panel); color: var(--cp-text); font: inherit; font-size: 14px;
              line-height: 1.55; white-space: pre-wrap; overflow-wrap: anywhere; user-select: text;
            }
            .cp-settings-section { margin-top: 34px; padding-top: 28px; border-top: 1px solid var(--cp-line); }
            .cp-section-heading { display: flex; align-items: flex-start; justify-content: space-between; gap: 18px; }
            .cp-section-heading h2 { margin: 0; font-size: 20px; }
            .cp-section-heading p { margin: 7px 0 0; color: var(--cp-subtle); }
            .cp-period-badge {
              flex: 0 0 auto; padding: 7px 10px; border-radius: 999px; color: var(--cp-accent);
              background: var(--cp-accent-soft); font-size: 13px; font-weight: 700; white-space: nowrap;
            }
            .cp-benefit-offsets { margin-top: 30px; }
            .cp-subheading h3 { margin: 0; font-size: 18px; }
            .cp-subheading p { margin: 5px 0 0; color: var(--cp-muted); font-size: 14px; }
            .cp-benefit-field + .cp-benefit-field { margin-top: 22px; padding-top: 4px; }
            .cp-actions { display: grid; grid-template-columns: 1fr 1.35fr; gap: 10px; margin-top: 28px; }
            .cp-button { min-height: 52px; padding: 13px 18px; border: 0; border-radius: 15px; background: var(--cp-soft); font-weight: 700; }
            .cp-button-primary { color: #17191d; background: var(--cp-accent); }
            .cp-button-danger { width: 100%; margin-top: 10px; color: var(--cp-danger); background: color-mix(in srgb, var(--cp-danger) 10%, var(--cp-soft)); }
            .cp-detail-back { padding: 8px 0; border: 0; background: transparent; color: var(--cp-subtle); }
            .cp-toast {
              position: fixed; left: 50%; bottom: 24px; translate: -50% 0; z-index: 20;
              padding: 12px 18px; border-radius: 999px; color: var(--cp-text); background: var(--cp-soft);
              box-shadow: 0 12px 30px color-mix(in srgb, #000 20%, transparent);
            }
            .cp-inbox-toolbar { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 12px; }
            .cp-inbox-toolbar label { display: inline-flex; align-items: center; gap: 8px; font-weight: 650; }
            .cp-inbox-toolbar input { width: 20px; height: 20px; accent-color: var(--cp-accent); }
            .cp-button-compact { min-height: 40px; padding: 8px 14px; border-radius: 12px; }
            .cp-row-select { display: none; width: 22px; height: 22px; margin: 2px 0 0; accent-color: var(--cp-accent); pointer-events: none; }
            .is-selecting .cp-row { grid-template-columns: auto minmax(0, 1fr) auto; }
            .is-selecting .cp-row-select { display: block; }
            .is-selecting .cp-row-badges { grid-column: 2 / -1; }
            .is-selecting .cp-row[aria-pressed="true"] { background: var(--cp-accent-soft); }
            .is-selecting .cp-row:disabled { opacity: .45; cursor: default; }
            .cp-bulk-bar {
              position: sticky; bottom: 0; z-index: 5; display: flex; align-items: center; justify-content: space-between; gap: 12px;
              margin-top: 18px; padding: 12px 16px calc(12px + env(safe-area-inset-bottom)); border-radius: 18px 18px 0 0;
              background: var(--cp-surface); box-shadow: 0 -8px 24px color-mix(in srgb, #000 12%, transparent); font-weight: 700;
            }
            .cp-bulk-backdrop { position: fixed; inset: 0; z-index: 20; background: color-mix(in srgb, #000 40%, transparent); }
            .cp-bulk-panel {
              position: fixed; left: 50%; bottom: 0; z-index: 21; width: min(100%, 640px); transform: translateX(-50%);
              max-height: 80vh; max-height: 80dvh; overflow-y: auto; overscroll-behavior: contain;
              padding: 20px 20px calc(20px + env(safe-area-inset-bottom)); border-radius: 20px 20px 0 0;
              background: var(--cp-surface); box-shadow: 0 -10px 30px color-mix(in srgb, #000 18%, transparent);
            }
            .cp-bulk-panel .cp-check-row { padding: 12px 14px; }
            .cp-bulk-panel .cp-actions { position: sticky; bottom: calc(-20px - env(safe-area-inset-bottom)); padding: 12px 0 calc(20px + env(safe-area-inset-bottom)); margin-bottom: calc(-20px - env(safe-area-inset-bottom)); background: var(--cp-surface); }
            .cp-bulk-panel h2 { margin: 0 0 14px; font-size: 18px; }
            .cp-bulk-panel h3 { margin: 18px 0 10px; color: var(--cp-subtle); font-size: 14px; }
            .cp-bulk-panel .cp-actions { margin-top: 18px; }
            .cp-sr-only { position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px; overflow: hidden; clip: rect(0,0,0,0); white-space: nowrap; border: 0; }
            @media (max-width: 520px) {
              .cp-header { padding: 16px; align-items: stretch; flex-direction: column; gap: 10px; }
              .cp-card-select { width: 100%; max-width: none; }
              .cp-main { padding: 28px 18px 100px; }
              .cp-panel { padding: 18px; }
              .cp-panel-head { align-items: center; }
              #view-dashboard .cp-metric-label { display: grid; gap: 3px; }
              #view-dashboard .cp-metric-label strong { justify-self: start; }
              .cp-detail-performance-panel .cp-metric-label { display: grid; gap: 4px; }
              .cp-detail-performance-panel .cp-metric-label strong { justify-self: start; }
              .cp-month-picker { padding: 16px; }
              .cp-section-heading { display: grid; gap: 12px; }
              .cp-period-badge { justify-self: start; }
              .cp-actions { grid-template-columns: 1fr 1.25fr; }
            }
            @media (prefers-reduced-motion: reduce) { .cp-progress span { transition: none; } }
            \#(ReviewSuggestionsWeb.styles)
            \#(CandidateCardSimulationWeb.styles)
          </style>
        </head>
        <body>
          <div class="cp-shell">
            <header class="cp-header">
              <div class="cp-brand"><strong>CherryPicker</strong><span id="context-label">미확인 거래</span></div>
              <select id="card-selector" class="cp-card-select" aria-label="카드 선택">
                <option value="">카드 선택</option>
              </select>
            </header>
            <nav class="cp-nav" aria-label="주요 메뉴">
              <button type="button" data-view="inbox" aria-current="page">미확인 거래</button>
              <button type="button" data-view="simulation">카드 시뮬레이션</button>
              <button type="button" data-view="dashboard" data-card-scoped hidden>대시보드</button>
              <button type="button" data-view="transactions" data-card-scoped hidden>거래</button>
              <button type="button" data-view="settings" data-card-scoped hidden>카드 설정</button>
            </nav>
            <main class="cp-main">
              <section id="view-inbox">
                <div class="cp-heading"><h1 id="inbox-heading" tabindex="-1"><span id="inbox-heading-label">미확인 거래</span> <span class="cp-accent"><span id="inbox-count">0</span>건</span></h1></div>
                \#(ReviewSuggestionsWeb.summary)
                <div id="inbox-toolbar" class="cp-inbox-toolbar" hidden>
                  <h2 id="inbox-section-title" class="cp-inbox-title" hidden></h2>
                  <label id="inbox-select-all-label" hidden><input id="inbox-select-all" type="checkbox" aria-label="전체 선택"><span id="inbox-selected-count">0건 선택</span></label>
                  <button id="inbox-select-toggle" class="cp-button cp-button-compact" type="button">여러 건 선택</button>
                </div>
                <div id="inbox-list" class="cp-list"></div>
                <p id="inbox-empty" class="cp-empty" hidden>확인할 거래가 없습니다.</p>
                <div id="bulk-bar" class="cp-bulk-bar" hidden>
                  <span id="bulk-bar-count">0건 선택</span>
                  <button id="bulk-open" class="cp-button cp-button-primary cp-button-compact" type="button">실적·혜택 설정</button>
                  <button id="suggestion-save" class="cp-button cp-button-primary cp-button-compact" type="button" hidden>추천대로 확정</button>
                </div>
                <div id="bulk-backdrop" class="cp-bulk-backdrop" hidden></div>
                <section id="bulk-panel" class="cp-bulk-panel" role="dialog" aria-modal="true" aria-labelledby="bulk-title" hidden>
                  <h2 id="bulk-title">선택한 거래 한 번에 확인</h2>
                  <div class="cp-choice-grid" role="radiogroup" aria-label="실적 인정 여부">
                    <div class="cp-choice"><input id="bulk-performance-included" name="bulk-performance" type="radio" value="included"><label for="bulk-performance-included">실적 인정</label></div>
                    <div class="cp-choice"><input id="bulk-performance-excluded" name="bulk-performance" type="radio" value="excluded"><label for="bulk-performance-excluded">실적 제외</label></div>
                  </div>
                  <div id="bulk-benefits"></div>
                  <div class="cp-actions"><button id="bulk-cancel" class="cp-button" type="button">닫기</button><button id="bulk-save" class="cp-button cp-button-primary" type="button" disabled>저장하고 확인</button></div>
                </section>
              </section>

              \#(CandidateCardSimulationWeb.body)

              <section id="view-dashboard" hidden>
                <div class="cp-heading"><h1 id="dashboard-title">카드 대시보드</h1><p id="dashboard-meta"></p></div>
                <div class="cp-period-wrap" data-period-control>
                  <div class="cp-period">
                    <button type="button" data-month-step="-1" aria-label="이전 달">‹</button>
                    <button class="cp-period-trigger" type="button" data-period-picker-trigger aria-haspopup="dialog" aria-expanded="false">
                      <strong data-period-label></strong><span aria-hidden="true">⌄</span>
                    </button>
                    <button type="button" data-month-step="1" aria-label="다음 달">›</button>
                  </div>
                  <section class="cp-month-picker" data-month-picker role="dialog" aria-label="연도와 월 선택" hidden>
                    <div class="cp-picker-head">
                      <button type="button" data-year-step="-1" aria-label="이전 연도">‹</button>
                      <strong data-picker-year></strong>
                      <button type="button" data-year-step="1" aria-label="다음 연도">›</button>
                    </div>
                    <div class="cp-month-grid" data-month-grid aria-label="월 선택"></div>
                  </section>
                </div>
                <div class="cp-panel">
                  <div class="cp-panel-head"><h2>실적</h2></div>
                  <div id="performance-value" class="cp-hero-value"><strong>0원</strong><span id="performance-target">/ 0원</span></div>
                  <p id="performance-remaining" class="cp-remaining">다음 실적 구간까지 <strong>0원</strong> 남았어요</p>
                  <div class="cp-progress" role="progressbar" id="performance-progress" aria-label="다음 실적 구간 진행도"><span></span></div>
                  <div class="cp-goal-meta"><span id="performance-goal-label"></span><span id="performance-goal-percent">0%</span></div>
                  <dl class="cp-breakdown">
                    <div><dt>실적 제외</dt><dd id="excluded-value">0원</dd></div>
                    <div><dt>미확인 거래</dt><dd id="unconfirmed-value" class="cp-unconfirmed">0건 · 0원</dd></div>
                  </dl>
                  <details class="cp-policy" id="performance-exclusion-policy">
                    <summary>
                      <span>실적 제외 항목</span>
                      <span class="cp-policy-summary-meta"><span id="performance-exclusion-count">0개</span><span class="cp-policy-chevron" aria-hidden="true">⌄</span></span>
                    </summary>
                    <ul class="cp-policy-list" id="performance-exclusion-list"></ul>
                  </details>
                </div>
                <div class="cp-panel">
                  <div class="cp-panel-head"><h2 id="benefit-panel-title">혜택</h2></div>
                  <div id="benefit-overview">
                    <p class="cp-hero-label" id="benefit-overview-label">받은 혜택</p>
                    <div class="cp-hero-value"><strong id="benefit-overview-received">0원</strong><span id="benefit-overview-maximum">/ 0원</span></div>
                    <div class="cp-progress" role="progressbar" id="benefit-overview-progress" aria-label="받은 혜택 비율"><span></span></div>
                  </div>
                  <div class="cp-benefit-summary">
                    <h3>혜택별 받은 금액</h3>
                    <div id="dashboard-benefits" class="cp-benefit-list"></div>
                  </div>
                  <details class="cp-policy" id="benefit-exclusion-policy">
                    <summary>
                      <span>혜택 제외 항목</span>
                      <span class="cp-policy-summary-meta"><span id="benefit-exclusion-count">0개</span><span class="cp-policy-chevron" aria-hidden="true">⌄</span></span>
                    </summary>
                    <ul class="cp-policy-list" id="benefit-exclusion-list"></ul>
                  </details>
                </div>
              </section>

              <section id="view-transactions" hidden>
                <div class="cp-heading"><h1 id="transactions-title">카드 거래</h1><p id="transactions-meta"></p></div>
                <div class="cp-period-wrap" data-period-control>
                  <div class="cp-period">
                    <button type="button" data-month-step="-1" aria-label="이전 달">‹</button>
                    <button class="cp-period-trigger" type="button" data-period-picker-trigger aria-haspopup="dialog" aria-expanded="false">
                      <strong data-period-label></strong><span aria-hidden="true">⌄</span>
                    </button>
                    <button type="button" data-month-step="1" aria-label="다음 달">›</button>
                  </div>
                  <section class="cp-month-picker" data-month-picker role="dialog" aria-label="연도와 월 선택" hidden>
                    <div class="cp-picker-head">
                      <button type="button" data-year-step="-1" aria-label="이전 연도">‹</button>
                      <strong data-picker-year></strong>
                      <button type="button" data-year-step="1" aria-label="다음 연도">›</button>
                    </div>
                    <div class="cp-month-grid" data-month-grid aria-label="월 선택"></div>
                  </section>
                </div>
                <div class="cp-filter" aria-label="거래 필터">
                  <button type="button" data-filter="all" aria-pressed="true">전체</button>
                  <button type="button" data-filter="approval" aria-pressed="false">승인</button>
                  <button type="button" data-filter="cancellation" aria-pressed="false">취소</button>
                  <button type="button" data-filter="excluded" aria-pressed="false">집계 제외</button>
                </div>
                <div id="transaction-list" class="cp-list"></div>
                <p id="transaction-empty" class="cp-empty" hidden>조건에 맞는 거래가 없습니다.</p>
              </section>

              <section id="view-settings" hidden>
                <div class="cp-heading"><h1>카드 설정</h1><p>카드 정보와 월별 수동 조정을 관리합니다.</p></div>
                <form id="settings-form">
                  <div class="cp-field"><label for="setting-name">카드 이름</label><input id="setting-name" required></div>
                  <div class="cp-field"><label for="setting-issuer">카드사</label><input id="setting-issuer" readonly></div>
                  <div class="cp-field"><label for="setting-last-four">끝 네 자리</label><input id="setting-last-four" inputmode="numeric" minlength="4" maxlength="4" required></div>
                  <section class="cp-settings-section" aria-labelledby="settings-offset-title">
                    <div class="cp-section-heading">
                      <div><h2 id="settings-offset-title">직전 월 실적 조정</h2></div>
                      <span class="cp-period-badge" id="settings-performance-period"></span>
                    </div>
                    <div class="cp-field">
                      <label for="setting-performance-offset" id="setting-performance-offset-label">실적 오프셋</label>
                      <input id="setting-performance-offset" data-offset-input type="text" inputmode="text" autocomplete="off" aria-describedby="setting-performance-offset-help setting-performance-offset-error">
                      <p class="cp-field-help" id="setting-performance-offset-help">이번 달 혜택 한도를 정할 때 직전 월 최종 실적에 더해집니다.</p>
                      <p class="cp-field-error" id="setting-performance-offset-error" hidden>원 단위 정수로 입력해주세요.</p>
                    </div>
                  </section>
                  <section class="cp-settings-section" aria-labelledby="settings-current-performance-offset-title">
                    <div class="cp-section-heading">
                      <div><h2 id="settings-current-performance-offset-title">이번 달 실적 조정</h2></div>
                      <span class="cp-period-badge" id="settings-current-performance-period"></span>
                    </div>
                    <div class="cp-field">
                      <label for="setting-current-performance-offset" id="setting-current-performance-offset-label">실적 오프셋</label>
                      <input id="setting-current-performance-offset" data-offset-input type="text" inputmode="text" autocomplete="off" aria-describedby="setting-current-performance-offset-help setting-current-performance-offset-error">
                      <p class="cp-field-help" id="setting-current-performance-offset-help">이번 달 실적 합계와 다음 실적 구간 진행도에 더해집니다.</p>
                      <p class="cp-field-error" id="setting-current-performance-offset-error" hidden>원 단위 정수로 입력해주세요.</p>
                    </div>
                  </section>
                  <section class="cp-settings-section" aria-labelledby="settings-benefit-offset-title">
                    <div class="cp-section-heading">
                      <div><h2 id="settings-benefit-offset-title">이번 달 혜택 조정</h2></div>
                      <span class="cp-period-badge" id="settings-benefit-period"></span>
                    </div>
                    <div class="cp-benefit-offsets">
                      <div class="cp-subheading"><h3>혜택별 오프셋</h3><p id="settings-benefit-help">각 혜택에만 따로 반영됩니다.</p></div>
                      <div id="settings-benefit-offsets"></div>
                    </div>
                  </section>
                  <div class="cp-actions"><span></span><button class="cp-button cp-button-primary" type="submit">저장</button></div>
                </form>
              </section>

              <section id="view-detail" hidden>
                <button id="detail-back" class="cp-detail-back" type="button">‹ 목록으로</button>
                <div class="cp-facts">
                  <div id="detail-card" class="cp-facts-card"></div>
                  <div id="detail-amount" class="cp-facts-amount"></div>
                  <dl class="cp-facts-grid">
                    <dt>사용처</dt><dd id="detail-merchant"></dd>
                    <dt>거래 종류</dt><dd id="detail-kind"></dd>
                    <dt>거래 일시</dt><dd id="detail-date"></dd>
                  </dl>
                </div>

                <div class="cp-switch-row">
                  <label for="aggregation-excluded">이 거래를 집계하지 않음</label>
                  <input id="aggregation-excluded" type="checkbox">
                </div>

                <div id="review-section" class="cp-section">
                  <h2>검토</h2>
                  <div id="detail-suggestion" class="cp-hint" hidden></div>
                  <div class="cp-field"><label>실적</label></div>
                  <div class="cp-choice-grid">
                    <div class="cp-choice"><input id="performance-included" name="performance" type="radio" value="included"><label for="performance-included">인정</label></div>
                    <div class="cp-choice"><input id="performance-excluded" name="performance" type="radio" value="excluded"><label for="performance-excluded">제외</label></div>
                  </div>
                  <div class="cp-panel cp-detail-performance-panel">
                    <div class="cp-metric-label"><span>반영 후 이번 달 실적</span><strong id="detail-performance-value">0원 / 0원</strong></div>
                    <p id="detail-performance-remaining" class="cp-remaining">다음 실적 구간까지 <strong>0원</strong> 남았어요</p>
                    <div class="cp-progress" id="detail-performance-progress" role="progressbar" aria-label="검토 반영 후 다음 실적 구간 진행도"><span></span></div>
                    <div class="cp-goal-meta"><span id="detail-performance-goal-label"></span><span id="detail-performance-goal-percent">0%</span></div>
                  </div>
                  <div class="cp-field"><label>해당 혜택</label></div>
                  <div id="detail-benefits"></div>
                </div>

                <div class="cp-section">
                  <div class="cp-field"><label for="detail-memo">메모</label><textarea id="detail-memo"></textarea></div>
                  <details class="cp-parse-details">
                    <summary>파싱 상태 보기</summary>
                    <p id="detail-parse-status" class="cp-status"></p>
                    <p class="cp-received-message-label">받은 문자 전체</p>
                    <pre id="detail-received-message" class="cp-received-message"></pre>
                  </details>
                  <div class="cp-actions"><button id="detail-cancel" class="cp-button" type="button">취소</button><button id="detail-save" class="cp-button cp-button-primary" type="button">저장하고 확인</button></div>
                  <button id="detail-delete" class="cp-button cp-button-danger" type="button">거래 삭제</button>
                </div>
              </section>

              <p id="page-error" class="cp-error" hidden></p>
              <div class="cp-sr-only" aria-hidden="true">\#(diagnostics)</div>
            </main>
          </div>
          <div id="toast" class="cp-toast" role="status" aria-live="polite" hidden>저장했습니다</div>

          <script>
            (() => {
              const $ = selector => document.querySelector(selector);
              const $$ = selector => Array.from(document.querySelectorAll(selector));
              const won = value => value == null ? '금액 미상' : `${Number(value).toLocaleString('ko-KR')}원`;
              const kindLabel = value => value === 'approval' ? '승인' : value === 'cancellation' ? '취소' : '종류 미상';
              const dateLabel = value => value ? new Intl.DateTimeFormat('ko-KR', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Seoul' }).format(new Date(value)) : '일시 미상';
              const monthKeyForDate = value => {
                const parts = new Intl.DateTimeFormat('en-US', { timeZone: 'Asia/Seoul', year: 'numeric', month: '2-digit' }).formatToParts(new Date(value));
                const part = type => parts.find(value => value.type === type)?.value;
                return `${part('year')}-${part('month')}`;
              };
              const currentMonth = monthKeyForDate(new Date());
              const earliestMonth = '2026-08';
              const state = { cards: [], selectedCardId: null, view: 'inbox', filter: 'all', month: currentMonth, activeTransaction: null, dashboard: null, returnView: 'inbox', inboxTransactions: [], selecting: false, reviewingSuggestions: false, savingBatch: false, selectedIds: new Set(), bulkSheetOpen: false, settingsPreviousOffsets: null, settingsCurrentOffsets: null };
              let inboxSequence = 0;
              let reviewPreviewSequence = 0;
              let visiblePickerYear = Number(currentMonth.slice(0, 4));
              const card = () => state.cards.find(value => value.id === state.selectedCardId);

              function shiftedMonth(value, offset) {
                const [year, month] = value.split('-').map(Number);
                const shifted = new Date(Date.UTC(year, month - 1 + offset, 1));
                return `${shifted.getUTCFullYear()}-${String(shifted.getUTCMonth() + 1).padStart(2, '0')}`;
              }

              function monthLabel(value) {
                const [year, month] = value.split('-').map(Number);
                return `${year}년 ${month}월`;
              }

              function clampedMonth(value) {
                if (value < earliestMonth) return earliestMonth;
                if (value > currentMonth) return currentMonth;
                return value;
              }

              function syncPeriodControls() {
                $$('[data-period-label]').forEach(value => { value.textContent = monthLabel(state.month); });
                $$('[data-month-step="-1"]').forEach(value => { value.disabled = state.month <= earliestMonth; });
                $$('[data-month-step="1"]').forEach(value => { value.disabled = state.month >= currentMonth; });
              }

              function closeMonthPickers({ restoreFocus = false } = {}) {
                $$('[data-month-picker]').forEach(picker => {
                  if (picker.hidden) return;
                  picker.hidden = true;
                  const trigger = picker.closest('[data-period-control]').querySelector('[data-period-picker-trigger]');
                  trigger.setAttribute('aria-expanded', 'false');
                  if (restoreFocus) trigger.focus();
                });
              }

              function renderMonthPickers() {
                const earliestYear = Number(earliestMonth.slice(0, 4));
                const currentYear = Number(currentMonth.slice(0, 4));
                $$('[data-month-picker]').forEach(picker => {
                  picker.querySelector('[data-picker-year]').textContent = `${visiblePickerYear}년`;
                  picker.querySelector('[data-year-step="-1"]').disabled = visiblePickerYear <= earliestYear;
                  picker.querySelector('[data-year-step="1"]').disabled = visiblePickerYear >= currentYear;
                  const grid = picker.querySelector('[data-month-grid]');
                  grid.replaceChildren(...Array.from({ length: 12 }, (_, index) => {
                    const month = index + 1;
                    const value = `${visiblePickerYear}-${String(month).padStart(2, '0')}`;
                    const button = document.createElement('button');
                    button.type = 'button';
                    button.textContent = `${month}월`;
                    button.disabled = value < earliestMonth || value > currentMonth;
                    button.setAttribute('aria-pressed', String(value === state.month));
                    button.addEventListener('click', () => selectMonth(value).catch(showError));
                    return button;
                  }));
                });
              }

              function openMonthPicker(control) {
                const picker = control.querySelector('[data-month-picker]');
                const trigger = control.querySelector('[data-period-picker-trigger]');
                const shouldOpen = picker.hidden;
                closeMonthPickers();
                if (!shouldOpen) return;
                visiblePickerYear = Number(state.month.slice(0, 4));
                renderMonthPickers();
                picker.hidden = false;
                trigger.setAttribute('aria-expanded', 'true');
                picker.querySelector('[aria-pressed="true"]:not(:disabled)')?.focus();
              }

              async function selectMonth(value) {
                state.month = clampedMonth(value);
                closeMonthPickers({ restoreFocus: true });
                if (state.view === 'dashboard') await loadDashboard();
                if (state.view === 'transactions') await loadTransactions();
              }

              function renderPolicyList(type, items) {
                $(`#${type}-exclusion-count`).textContent = `${items.length}개`;
                const list = $(`#${type}-exclusion-list`);
                list.replaceChildren(...items.map(item => {
                  const row = document.createElement('li'); row.textContent = item; return row;
                }));
                $(`#${type}-exclusion-policy`).hidden = items.length === 0;
              }

              async function api(path, options = {}) {
                const headers = new Headers(options.headers || {});
                if (options.body) {
                  headers.set('Content-Type', 'application/json');
                }
                const method = (options.method || 'GET').toUpperCase();
                if (method !== 'GET' && method !== 'HEAD') {
                  headers.set('X-CherryPicker-CSRF', 'same-origin');
                }
                const response = await fetch(path, { ...options, headers });
                if (!response.ok) {
                  const error = new Error(response.status === 409 ? '다른 화면에서 거래가 변경됐어요. 목록에서 다시 확인해 주세요.' : `요청을 처리하지 못했습니다 (${response.status})`);
                  error.status = response.status;
                  throw error;
                }
                return response.json();
              }

              function showError(error) {
                $('#page-error').textContent = error instanceof Error ? error.message : '요청을 처리하지 못했습니다.';
                $('#page-error').hidden = false;
              }

              function clearError() { $('#page-error').hidden = true; }

              function setCurrentTab(view) {
                $$('.cp-nav button').forEach(button => {
                  if (button.dataset.view === view) button.setAttribute('aria-current', 'page');
                  else button.removeAttribute('aria-current');
                });
              }

              function setCardNavigationVisible(visible) {
                $$('[data-card-scoped]').forEach(button => { button.hidden = !visible; });
              }

              function applyCardTheme() {
                const selected = card();
                $('.cp-shell').dataset.cardTheme = selected?.benefitLimitPolicy?.type === 'perBenefit'
                  ? 'per-benefit'
                  : 'integrated';
              }

              async function showView(view) {
                reviewPreviewSequence += 1;
                clearError();
                closeMonthPickers();
                if (view === 'inbox' || view === 'simulation') {
                  state.selectedCardId = null;
                  $('#card-selector').value = '';
                  setCardNavigationVisible(false);
                }
                applyCardTheme();
                state.view = view;
                $$('[id^="view-"]').forEach(section => { section.hidden = section.id !== `view-${view}`; });
                setCurrentTab(view === 'detail' ? state.returnView : view);
                const labels = { inbox: '미확인 거래', simulation: '카드 시뮬레이션', dashboard: '대시보드', transactions: '거래', settings: '카드 설정', detail: '거래 검토' };
                $('#context-label').textContent = labels[view];
                if (view === 'inbox') await loadInbox();
                if (view === 'simulation') await loadCandidateCardSimulation();
                if (view === 'dashboard') await loadDashboard();
                if (view === 'transactions') await loadTransactions();
                if (view === 'settings') await loadSettings();
              }

              \#(ReviewSuggestionsWeb.script)

              function transactionRow(transaction, includeCard, selectable = false) {
                const cardLabel = transaction.cardDisplayName && transaction.cardLastFour
                  ? `${transaction.cardDisplayName} · ${transaction.cardLastFour}`
                  : '카드 미배정';
                const button = document.createElement('button');
                button.type = 'button';
                button.className = 'cp-row';
                const main = document.createElement('span'); main.className = 'cp-row-main';
                if (selectable) {
                  const check = document.createElement('input'); check.type = 'checkbox'; check.className = 'cp-row-select'; check.tabIndex = -1; check.setAttribute('aria-hidden', 'true');
                  check.checked = state.selectedIds.has(transaction.id);
                  button.append(check);
                }
                if (includeCard) {
                  const cardText = document.createElement('span'); cardText.className = 'cp-row-card'; cardText.textContent = cardLabel; main.append(cardText);
                }
                const merchant = document.createElement('span'); merchant.className = 'cp-row-merchant'; merchant.textContent = transaction.merchant || '확인 필요';
                const meta = document.createElement('span'); meta.className = 'cp-row-meta'; meta.textContent = `${kindLabel(transaction.kind)} · ${dateLabel(transaction.occurredAt)}`;
                main.append(merchant, meta);
                const side = document.createElement('span'); side.className = 'cp-row-side';
                const amount = document.createElement('span'); amount.className = `cp-row-amount${transaction.kind === 'cancellation' ? ' is-cancellation' : ''}`; amount.textContent = `${transaction.kind === 'cancellation' ? '−' : ''}${won(transaction.amount)}`;
                const status = document.createElement('span'); status.className = `cp-status${transaction.reviewStatus === 'unreviewed' ? ' is-unconfirmed' : ''}`; status.textContent = transaction.aggregationExcluded ? '집계 제외' : transaction.reviewStatus === 'unreviewed' ? '미확인' : '확인';
                side.append(amount, status); button.append(main, side);
                const hint = document.createElement('span');
                if (selectable) {
                  hint.className = 'cp-hint';
                  renderSuggestionHint(hint, transaction);
                  if (!hint.hidden) button.append(hint);
                  if (hasFullSuggestion(transaction)) { status.classList.remove('is-unconfirmed'); status.textContent = '추천'; }
                }
                const badgeLabels = [];
                if (transaction.reviewStatus === 'reviewed' && !transaction.aggregationExcluded) {
                  if (transaction.performance === 'included') badgeLabels.push('실적');
                  const transactionCard = state.cards.find(value => value.id === transaction.cardId);
                  (transactionCard?.benefits || []).forEach(benefit => {
                    if (transaction.benefitIds.includes(benefit.id)) badgeLabels.push(benefit.shortLabel);
                  });
                }
                if (badgeLabels.length > 0) {
                  const badges = document.createElement('span'); badges.className = 'cp-row-badges';
                  badgeLabels.forEach(label => {
                    const badge = document.createElement('span'); badge.className = 'cp-row-badge'; badge.textContent = label; badges.append(badge);
                  });
                  button.append(badges);
                }
                const decisionLabel = badgeLabels.length > 0
                  ? `, ${badgeLabels.join(' · ')} ${transaction.kind === 'cancellation' ? '차감 반영' : '인정'}`
                  : '';
                button.setAttribute('aria-label', `${cardLabel}, ${transaction.merchant || '확인 필요'}, ${amount.textContent}, ${kindLabel(transaction.kind)}, ${status.textContent}${decisionLabel}${hint.childElementCount ? ', ' + Array.from(hint.children, child => child.textContent).join(', ') : ''}, 상세 검토`);
                button.addEventListener('click', () => {
                  if (selectable && state.selecting) { toggleInboxSelection(transaction.id); return; }
                  openDetail(transaction.id).catch(showError);
                });
                if (selectable) {
                  button.dataset.transactionId = transaction.id;
                  if (state.selecting) {
                    button.setAttribute('aria-pressed', String(state.selectedIds.has(transaction.id)));
                    button.disabled = !transaction.cardId;
                    button.setAttribute('aria-label', `${button.getAttribute('aria-label').replace(/, 상세 검토$/, '')}, ${transaction.cardId ? '선택' : '카드 미배정이라 선택 불가'}`);
                  }
                }
                return button;
              }

              async function loadCards() {
                const data = await api('/api/v1/cards');
                state.cards = data.cards;
                const selector = $('#card-selector');
                selector.replaceChildren(new Option('카드 선택', ''));
                data.cards.forEach(value => selector.add(new Option(`${value.displayName} · ${value.lastFour}`, value.id)));
              }

              async function loadInbox() {
                const sequence = ++inboxSequence;
                const data = await api('/api/v1/transactions?scope=unreviewed');
                if (sequence !== inboxSequence || state.view !== 'inbox') return;
                $('#inbox-feedback').hidden = true;
                state.inboxTransactions = data.transactions;
                resetInboxSelection();
                renderInbox();
              }

              const selectableInboxTransactions = () => state.inboxTransactions.filter(
                value => state.reviewingSuggestions ? hasFullSuggestion(value) : value.cardId
              );

              function renderInbox() {
                const list = $('#inbox-list');
                $('#inbox-empty').hidden = state.inboxTransactions.length !== 0;
                list.classList.toggle('is-selecting', state.selecting);
                const suggested = state.inboxTransactions.filter(hasFullSuggestion);
                const manual = state.inboxTransactions.filter(value => !hasFullSuggestion(value));
                const grouped = !state.selecting && suggested.length > 0 && manual.length > 0;
                $('#inbox-heading-label').textContent = state.reviewingSuggestions ? '자동 분류' : '미확인 거래';
                $('#inbox-count').textContent = state.reviewingSuggestions ? suggested.length : state.inboxTransactions.length;
                renderSuggestionSummary(suggested);
                const title = $('#inbox-section-title');
                title.hidden = !grouped;
                title.textContent = `직접 확인 ${manual.length}건`;
                const visible = state.reviewingSuggestions ? suggested : grouped ? manual : state.inboxTransactions;
                list.replaceChildren(...visible.map(value => transactionRow(value, true, true)));
                if (grouped) {
                  const heading = document.createElement('h2');
                  heading.className = 'cp-inbox-title'; heading.textContent = `자동 분류 ${suggested.length}건`;
                  list.append(heading, ...suggested.map(value => transactionRow(value, true, true)));
                }
                $('#inbox-toolbar').hidden = selectableInboxTransactions().length === 0 && !state.selecting;
                $('#inbox-select-toggle').textContent = state.selecting ? '선택 취소' : '여러 건 선택';
                $('#inbox-select-all-label').hidden = !state.selecting;
                renderBulkPanel();
              }

              function toggleInboxSelection(id) {
                if (state.savingBatch) return;
                if (state.selectedIds.has(id)) state.selectedIds.delete(id); else state.selectedIds.add(id);
                const row = $(`#inbox-list [data-transaction-id="${id}"]`);
                if (row) {
                  row.setAttribute('aria-pressed', String(state.selectedIds.has(id)));
                  row.querySelector('.cp-row-select').checked = state.selectedIds.has(id);
                }
                renderBulkPanel();
              }

              function setBulkSheetOpen(open) {
                state.bulkSheetOpen = open;
                renderBulkPanel();
                if (open) { $('#bulk-panel').scrollTop = 0; $('#bulk-performance-included').focus({ preventScroll: true }); }
                else if (!$('#bulk-bar').hidden) $('#bulk-open').focus({ preventScroll: true });
              }

              function resetInboxSelection() {
                state.selecting = false;
                state.reviewingSuggestions = false;
                state.bulkSheetOpen = false;
                state.selectedIds = new Set();
                $$('input[name="bulk-performance"], #bulk-benefits input').forEach(input => { input.checked = false; });
              }

              function setInboxSelecting(selecting, suggestions = false) {
                if (state.savingBatch) return;
                resetInboxSelection();
                state.selecting = selecting;
                state.reviewingSuggestions = suggestions;
                if (suggestions) state.selectedIds = new Set(selectableInboxTransactions().map(value => value.id));
                $('#inbox-feedback').hidden = true;
                renderInbox();
                $('#inbox-heading').focus({ preventScroll: true });
                window.scrollTo(0, 0);
              }

              function selectedInboxTransactions() {
                return state.inboxTransactions.filter(value => state.selectedIds.has(value.id));
              }

              function renderBulkPanel() {
                const selected = selectedInboxTransactions();
                const selectable = selectableInboxTransactions();
                $('#inbox-selected-count').textContent = `${selected.length}건 선택`;
                const selectAll = $('#inbox-select-all');
                selectAll.checked = selectable.length > 0 && selected.length === selectable.length;
                selectAll.indeterminate = selected.length > 0 && selected.length < selectable.length;
                const hasSelection = state.selecting && selected.length > 0;
                if (!hasSelection) state.bulkSheetOpen = false;
                $('#bulk-bar').hidden = !hasSelection || state.bulkSheetOpen;
                $('#bulk-bar-count').textContent = `${selected.length}건 선택`;
                $('#bulk-open').hidden = state.reviewingSuggestions;
                $('#suggestion-save').hidden = !state.reviewingSuggestions;
                $('#suggestion-save').disabled = state.savingBatch;
                $('#suggestion-save').textContent = state.savingBatch ? '저장 중…' : '추천대로 확정';
                $('#inbox-select-all').disabled = state.savingBatch;
                $('#inbox-select-toggle').disabled = state.savingBatch;
                const panel = $('#bulk-panel');
                panel.hidden = !state.bulkSheetOpen;
                $('#bulk-backdrop').hidden = !state.bulkSheetOpen;
                document.body.style.overflow = state.bulkSheetOpen ? 'hidden' : '';
                if (panel.hidden) return;
                $('#bulk-title').textContent = `선택한 ${selected.length}건 한 번에 확인`;
                const checkedBenefits = new Set($$('#bulk-benefits input:checked').map(input => input.value));
                const cardIds = [...new Set(selected.map(value => value.cardId))];
                const groups = cardIds.map(cardId => state.cards.find(value => value.id === cardId)).filter(value => value && value.benefits.length > 0);
                const container = $('#bulk-benefits'); container.replaceChildren();
                groups.forEach(selectedCard => {
                  const count = selected.filter(value => value.cardId === selectedCard.id).length;
                  const heading = document.createElement('h3');
                  heading.textContent = groups.length > 1 || cardIds.length > 1
                    ? `${selectedCard.displayName} · ${selectedCard.lastFour} 혜택 (${count}건)`
                    : '혜택';
                  container.append(heading);
                  selectedCard.benefits.forEach(benefit => {
                    const key = `${selectedCard.id}:${benefit.id}`;
                    const row = document.createElement('div'); row.className = 'cp-check-row';
                    const checkbox = document.createElement('input'); checkbox.type = 'checkbox'; checkbox.id = `bulk-benefit-${selectedCard.id}-${benefit.id}`; checkbox.value = key; checkbox.checked = checkedBenefits.has(key);
                    const label = document.createElement('label'); label.htmlFor = checkbox.id; label.textContent = benefit.label;
                    row.append(checkbox, label); container.append(row);
                  });
                });
                updateBulkSaveState();
              }

              function updateBulkSaveState() {
                const performance = document.querySelector('input[name="bulk-performance"]:checked')?.value;
                $('#bulk-save').disabled = state.savingBatch || !performance || selectedInboxTransactions().length === 0;
              }

              async function saveBulkReview() {
                const selected = selectedInboxTransactions();
                const performance = document.querySelector('input[name="bulk-performance"]:checked')?.value || null;
                if (selected.length === 0) return;
                if (!performance) { showError(new Error('실적 인정 또는 제외를 선택해 주세요.')); return; }
                const checked = $$('#bulk-benefits input:checked').map(input => input.value.split(':'));
                const items = selected.map(transaction => ({
                  id: transaction.id,
                  review: {
                    performance,
                    benefitIds: checked.filter(([cardId]) => cardId === transaction.cardId).map(([, benefitId]) => benefitId),
                    memo: transaction.memo || ''
                  },
                  aggregationExcluded: false
                }));
                await submitBatch(items, false);
              }

              async function submitBatch(items, confirmSuggestions) {
                if (!items.length || state.savingBatch) return;
                const feedback = $('#inbox-feedback');
                feedback.hidden = true;
                state.savingBatch = true;
                renderBulkPanel();
                let saved = false;
                try {
                  await api('/api/v1/transactions/bulk-review', {
                    method: 'POST', body: JSON.stringify({ items, confirmSuggestions })
                  });
                  saved = true;
                  clearError();
                  toast(`${items.length}건을 확인했습니다`);
                  const completed = new Set(items.map(item => item.id));
                  state.inboxTransactions = state.inboxTransactions.filter(t => !completed.has(t.id));
                  resetInboxSelection();
                  renderInbox();
                  if (state.view === 'inbox') {
                    window.scrollTo(0, 0);
                    await loadInbox();
                  }
                } catch (error) {
                  if (state.view !== 'inbox') throw error;
                  if (state.bulkSheetOpen) setBulkSheetOpen(false);
                  const stale = !saved && (error.status === 409 || error.status === 404);
                  if (stale) {
                    resetInboxSelection();
                    renderInbox();
                    await loadInbox();
                  }
                  feedback.textContent = saved ? '저장했지만 목록을 불러오지 못했어요. 새로고침해 주세요.'
                    : stale ? '거래나 추천이 바뀌어 저장하지 않았어요. 다시 선택해 주세요.' : error.message;
                  feedback.hidden = false;
                  window.scrollTo(0, 0);
                } finally {
                  state.savingBatch = false;
                  renderBulkPanel();
                }
              }

              function setProgress(element, current, maximum) {
                const percent = maximum > 0 ? Math.max(0, Math.min(100, current / maximum * 100)) : 0;
                element.setAttribute('aria-valuemin', String(Math.min(0, current))); element.setAttribute('aria-valuemax', String(maximum)); element.setAttribute('aria-valuenow', String(current));
                element.querySelector('span').style.width = `${percent}%`;
              }

              function performanceGoalFor(currentAmount, selectedCard) {
                const thresholds = [...new Set((selectedCard?.performanceThresholdAmounts || [])
                  .filter(value => Number.isInteger(value) && value > 0))].sort((left, right) => left - right);
                const targetAmount = thresholds.find(value => currentAmount < value) || thresholds.at(-1) || 1;
                return {
                  currentAmount,
                  targetAmount,
                  remainingAmount: Math.max(0, targetAmount - currentAmount)
                };
              }

              function renderPerformanceGoal(performance, selectedCard, detail = false) {
                const thresholds = selectedCard?.performanceThresholdAmounts || [];
                const multipleThresholds = thresholds.length > 1;
                const highestThreshold = thresholds.at(-1) || performance.targetAmount;
                const achieved = performance.remainingAmount === 0;
                const highestAchieved = multipleThresholds && performance.currentAmount >= highestThreshold;
                const value = detail ? $('#detail-performance-value') : $('#performance-value strong');
                const target = detail ? null : $('#performance-target');
                const remaining = detail ? $('#detail-performance-remaining') : $('#performance-remaining');
                const progress = detail ? $('#detail-performance-progress') : $('#performance-progress');
                const goalLabel = detail ? $('#detail-performance-goal-label') : $('#performance-goal-label');
                const percentLabel = detail ? $('#detail-performance-goal-percent') : $('#performance-goal-percent');
                const percent = Math.round(Math.max(0, Math.min(100, performance.currentAmount / performance.targetAmount * 100)));

                if (detail) value.textContent = `${won(performance.currentAmount)} / ${won(performance.targetAmount)}`;
                else {
                  value.textContent = won(performance.currentAmount);
                  target.textContent = `/ ${won(performance.targetAmount)}`;
                }
                remaining.replaceChildren();
                if (achieved) {
                  const message = document.createElement('strong');
                  message.textContent = highestAchieved ? '최고 실적 구간을 달성했어요' : '실적 조건을 달성했어요';
                  remaining.append(message);
                } else {
                  remaining.append(multipleThresholds ? '다음 실적 구간까지 ' : '실적 조건까지 ');
                  const amount = document.createElement('strong'); amount.textContent = won(performance.remainingAmount);
                  remaining.append(amount, ' 남았어요');
                }
                goalLabel.textContent = multipleThresholds
                  ? highestAchieved
                    ? `${highestThreshold / 10_000}만원 이상 최고 구간`
                    : `${performance.targetAmount / 10_000}만원 실적 구간`
                  : `${performance.targetAmount / 10_000}만원 실적 조건`;
                percentLabel.textContent = `${percent}%`;
                setProgress(progress, performance.currentAmount, performance.targetAmount);
              }

              async function loadDashboard() {
                if (!state.selectedCardId) return showView('inbox');
                syncPeriodControls();
                const data = await api(`/api/v1/cards/${state.selectedCardId}/dashboard?month=${state.month}`);
                state.dashboard = data.dashboard;
                const selected = card();
                $('#dashboard-title').textContent = selected.displayName;
                $('#dashboard-meta').textContent = `${selected.issuerCode} · ${selected.lastFour}`;
                const performance = data.dashboard.performance;
                const performanceValue = $('#performance-value');
                performanceValue.classList.toggle('is-negative', performance.currentAmount < 0);
                renderPerformanceGoal(performance, selected);
                $('#excluded-value').textContent = won(performance.excludedAmount);
                $('#unconfirmed-value').textContent = `${performance.unconfirmedCount}건 · ${won(performance.unconfirmedAmount)}`;
                const integrated = data.dashboard.benefitLimit.type === 'integrated';
                const overviewReceived = integrated
                  ? data.dashboard.benefitLimit.receivedAmount || 0
                  : data.dashboard.benefits.reduce((sum, value) => sum + value.receivedAmount, 0);
                const overviewMaximum = integrated
                  ? data.dashboard.benefitLimit.maximumAmount || 0
                  : data.dashboard.benefits.reduce((sum, value) => sum + (value.maximumAmount || 0), 0);
                $('#benefit-overview-label').textContent = integrated ? '받은 통합혜택' : '받은 혜택';
                $('#benefit-overview-received').textContent = won(overviewReceived);
                $('#benefit-overview-maximum').textContent = `/ ${won(overviewMaximum)}`;
                setProgress($('#benefit-overview-progress'), overviewReceived, overviewMaximum);
                const benefits = $('#dashboard-benefits'); benefits.replaceChildren();
                data.dashboard.benefits.forEach(value => {
                  const wrap = document.createElement('div'); wrap.className = 'cp-benefit';
                  const label = document.createElement('div'); label.className = 'cp-metric-label';
                  const name = document.createElement('span'); name.className = 'cp-benefit-name'; name.textContent = value.label;
                  const amount = document.createElement('strong'); amount.textContent = integrated ? won(value.receivedAmount) : `${won(value.receivedAmount)} / ${won(value.maximumAmount)}`;
                  label.append(name, amount);
                  const definition = selected.benefits.find(benefit => benefit.id === value.id);
                  const terms = document.createElement('p'); terms.className = 'cp-benefit-terms'; terms.textContent = definition ? benefitTerms(definition) : '';
                  wrap.append(label);
                  if (!integrated) {
                    const progress = document.createElement('div'); progress.className = 'cp-progress'; progress.setAttribute('role', 'progressbar'); progress.setAttribute('aria-label', value.label); progress.append(document.createElement('span'));
                    setProgress(progress, value.receivedAmount, value.maximumAmount); wrap.append(progress);
                  }
                  wrap.append(terms); benefits.append(wrap);
                });
                if (data.dashboard.benefits.length === 0) {
                  const empty = document.createElement('p'); empty.className = 'cp-empty'; empty.textContent = '등록된 혜택이 없습니다.'; benefits.append(empty);
                }
                renderPolicyList('performance', selected.performanceExclusions || []);
                renderPolicyList('benefit', selected.benefitExclusions || []);
              }

              async function loadTransactions() {
                if (!state.selectedCardId) return showView('inbox');
                syncPeriodControls();
                const selected = card(); $('#transactions-meta').textContent = `${selected.displayName} · ${selected.lastFour}`;
                const data = await api(`/api/v1/cards/${state.selectedCardId}/transactions?filter=${state.filter}&month=${state.month}`);
                $('#transactions-title').textContent = `${Number(state.month.slice(5))}월 거래 ${data.transactions.length}건`;
                const list = $('#transaction-list'); list.replaceChildren(...data.transactions.map(value => transactionRow(value, false)));
                $('#transaction-empty').hidden = data.transactions.length !== 0;
              }

              function parseOffsetAmount(value) {
                const compact = value.replaceAll(',', '').trim();
                if (!/^-?\d+$/.test(compact)) return null;
                const amount = Number(compact);
                return Number.isSafeInteger(amount) ? amount : null;
              }

              function setOffsetInputError(input, hasError) {
                input.setAttribute('aria-invalid', String(hasError));
                $(`#${input.id}-error`).hidden = !hasError;
              }

              function validateOffsetInput(input) {
                const amount = parseOffsetAmount(input.value);
                setOffsetInputError(input, amount === null);
                return amount;
              }

              function prepareOffsetInput(input) {
                input.addEventListener('input', () => {
                  if (input.getAttribute('aria-invalid') === 'true') validateOffsetInput(input);
                });
                input.addEventListener('blur', () => validateOffsetInput(input));
              }

              async function loadSettings() {
                const selected = card(); if (!selected) return;
                $('#setting-name').value = selected.displayName; $('#setting-issuer').value = selected.issuerCode;
                $('#setting-last-four').value = selected.lastFour;
                const previousMonth = shiftedMonth(currentMonth, -1);
                $('#settings-performance-period').textContent = monthLabel(previousMonth);
                $('#settings-current-performance-period').textContent = monthLabel(currentMonth);
                $('#settings-benefit-period').textContent = monthLabel(currentMonth);
                $('#setting-performance-offset-label').textContent = `${Number(previousMonth.slice(5))}월 실적 오프셋`;
                $('#setting-current-performance-offset-label').textContent = `${Number(currentMonth.slice(5))}월 실적 오프셋`;
                const [previousData, currentData] = await Promise.all([
                  api(`/api/v1/cards/${state.selectedCardId}/monthly-offsets?month=${previousMonth}`),
                  api(`/api/v1/cards/${state.selectedCardId}/monthly-offsets?month=${currentMonth}`)
                ]);
                state.settingsPreviousOffsets = previousData.monthlyOffsets;
                state.settingsCurrentOffsets = currentData.monthlyOffsets;
                const offsets = currentData.monthlyOffsets;
                const performanceInput = $('#setting-performance-offset');
                performanceInput.value = String(previousData.monthlyOffsets.performanceOffsetAmount);
                setOffsetInputError(performanceInput, false);
                const currentPerformanceInput = $('#setting-current-performance-offset');
                currentPerformanceInput.value = String(currentData.monthlyOffsets.performanceOffsetAmount);
                setOffsetInputError(currentPerformanceInput, false);

                const values = new Map(offsets.benefitOffsets.map(value => [value.benefitId, value.offsetAmount]));
                const container = $('#settings-benefit-offsets');
                container.replaceChildren(...selected.benefits.map(benefit => {
                  const wrap = document.createElement('div'); wrap.className = 'cp-benefit-field';
                  const field = document.createElement('div'); field.className = 'cp-field';
                  const inputID = `setting-benefit-offset-${benefit.id}`;
                  const label = document.createElement('label'); label.htmlFor = inputID; label.textContent = benefit.label;
                  const input = document.createElement('input'); input.id = inputID; input.type = 'text'; input.inputMode = 'text'; input.autocomplete = 'off'; input.dataset.offsetInput = ''; input.dataset.benefitId = benefit.id; input.value = String(values.get(benefit.id) || 0); input.setAttribute('aria-describedby', `${inputID}-help ${inputID}-error`);
                  const help = document.createElement('p'); help.className = 'cp-field-help'; help.id = `${inputID}-help`; help.textContent = selected.benefitLimitPolicy.type === 'integrated' ? '전체 합계는 통합혜택한도를 넘지 않습니다.' : `적용 결과는 0원에서 월 최대 ${won(benefit.maximumAmount)} 사이로 제한됩니다.`;
                  const error = document.createElement('p'); error.className = 'cp-field-error'; error.id = `${inputID}-error`; error.textContent = '원 단위 정수로 입력해주세요.'; error.hidden = true;
                  field.append(label, input, help, error); wrap.append(field); prepareOffsetInput(input); return wrap;
                }));
              }

              function benefitTerms(benefit) {
                const values = [];
                if (benefit.eligibleMerchants.length > 0) values.push(`대상: ${benefit.eligibleMerchants.join(', ')}`);
                if (benefit.minimumTransactionAmount > 0) values.push(`조건: 건당 ${won(benefit.minimumTransactionAmount)} 이상`);
                if (benefit.recurringPaymentOnly) values.push('조건: 월 정기결제');
                benefit.exclusionNotes.forEach(note => values.push(`제외: ${note}`));
                return values.join('\n');
              }

              async function updateReviewPreview() {
                const sequence = ++reviewPreviewSequence;
                const transaction = state.activeTransaction, selectedCard = card();
                if (!transaction || !state.dashboard || !selectedCard) return;
                const excluded = $('#aggregation-excluded').checked;
                $('#review-section').classList.toggle('is-disabled', excluded);
                $$('#review-section input').forEach(input => { input.disabled = excluded; });
                const performance = excluded ? null : document.querySelector('input[name="performance"]:checked')?.value || null;
                const benefitIds = excluded ? [] : $$('#detail-benefits input:checked').map(input => input.value);
                const isCurrent = () => sequence === reviewPreviewSequence
                  && state.activeTransaction?.id === transaction.id && state.view === 'detail';
                selectedCard.benefits.forEach(benefit => {
                  const wrap = document.getElementById(`benefit-progress-${benefit.id}`);
                  wrap.hidden = !benefitIds.includes(benefit.id);
                  wrap.querySelector('strong').textContent = '계산 중…';
                  wrap.querySelector('.cp-progress').hidden = true;
                });
                try {
                  const data = await api(`/api/v1/transactions/${transaction.id}/review-preview`, {
                    method: 'POST',
                    body: JSON.stringify({ review: { performance, benefitIds, memo: '' }, aggregationExcluded: excluded })
                  });
                  if (!isCurrent()) return;
                  const dashboard = data.dashboard;
                  clearError();
                  renderPerformanceGoal(performanceGoalFor(dashboard.performance.currentAmount, selectedCard), selectedCard, true);
                  selectedCard.benefits.forEach(benefit => {
                    const value = dashboard.benefits.find(value => value.id === benefit.id);
                    const integrated = dashboard.benefitLimit.type === 'integrated';
                    const received = integrated ? dashboard.benefitLimit.receivedAmount : value.receivedAmount;
                    const maximum = integrated ? dashboard.benefitLimit.maximumAmount : value.maximumAmount;
                    const wrap = document.getElementById(`benefit-progress-${benefit.id}`);
                    wrap.querySelector('strong').textContent = maximum == null ? won(received) : `${won(received)} / ${won(maximum)}`;
                    const progress = wrap.querySelector('.cp-progress');
                    progress.hidden = maximum == null;
                    if (maximum != null) setProgress(progress, received, maximum);
                  });
                } catch (error) {
                  if (!isCurrent()) return;
                  selectedCard.benefits.forEach(benefit => {
                    document.getElementById(`benefit-progress-${benefit.id}`).querySelector('strong').textContent = '계산 실패';
                  });
                  showError(error);
                }
              }

              async function openDetail(id) {
                reviewPreviewSequence += 1;
                clearError();
                state.returnView = state.view;
                const data = await api(`/api/v1/transactions/${id}`); state.activeTransaction = data.transaction;
                const transaction = data.transaction;
                state.selectedCardId = transaction.cardId || null; $('#card-selector').value = state.selectedCardId || ''; setCardNavigationVisible(Boolean(state.selectedCardId));
                state.month = monthKeyForDate(transaction.occurredAt);
                if (state.selectedCardId) {
                  const dashboardData = await api(`/api/v1/cards/${state.selectedCardId}/dashboard?month=${state.month}`); state.dashboard = dashboardData.dashboard;
                } else {
                  state.dashboard = null;
                }
                $('#detail-card').textContent = transaction.cardDisplayName && transaction.cardLastFour ? `${transaction.cardDisplayName} · ${transaction.cardLastFour}` : '카드 미배정';
                $('#detail-amount').textContent = won(transaction.amount); $('#detail-merchant').textContent = transaction.merchant || '확인 필요';
                $('#detail-kind').textContent = kindLabel(transaction.kind); $('#detail-date').textContent = dateLabel(transaction.occurredAt);
                $('#detail-parse-status').textContent = transaction.parseStatus === 'parsed' ? '문자를 정상적으로 분류했습니다.' : '문자 분류를 확인해야 합니다.';
                $('#detail-received-message').textContent = data.receivedMessage;
                $('#aggregation-excluded').checked = transaction.aggregationExcluded;
                renderSuggestionHint($('#detail-suggestion'), transaction, true);
                const suggestion = transaction.reviewStatus === 'unreviewed' ? transaction.reviewSuggestion : null;
                const performance = transaction.performance ?? suggestion?.performance;
                const benefitIds = hasFullSuggestion(transaction) ? suggestion.benefitIds : transaction.benefitIds;
                $('#performance-included').checked = performance === 'included';
                $('#performance-excluded').checked = performance === 'excluded';
                $('#detail-memo').value = transaction.memo || '';
                const benefits = $('#detail-benefits'); benefits.replaceChildren();
                (card()?.benefits || []).forEach(benefit => {
                  const row = document.createElement('div'); row.className = 'cp-check-row';
                  const checkbox = document.createElement('input'); checkbox.type = 'checkbox'; checkbox.id = `benefit-${benefit.id}`; checkbox.value = benefit.id; checkbox.checked = benefitIds.includes(benefit.id);
                  const label = document.createElement('label'); label.htmlFor = checkbox.id; label.textContent = benefit.label;
                  const wrap = document.createElement('div'); wrap.className = 'cp-check-progress'; wrap.id = `benefit-progress-${benefit.id}`;
                  const metric = document.createElement('div'); metric.className = 'cp-metric-label'; const caption = document.createElement('span'); caption.textContent = '받은 혜택'; const amount = document.createElement('strong'); metric.append(caption, amount);
                  const progress = document.createElement('div'); progress.className = 'cp-progress'; progress.setAttribute('role', 'progressbar'); progress.setAttribute('aria-label', benefit.label); progress.append(document.createElement('span'));
                  wrap.append(metric, progress); row.append(checkbox, label, wrap); benefits.append(row); checkbox.addEventListener('change', updateReviewPreview);
                });
                const isAssigned = Boolean(state.selectedCardId);
                $('#detail-save').disabled = !isAssigned;
                $('#review-section').classList.toggle('is-disabled', !isAssigned);
                $$('#review-section input').forEach(input => { input.disabled = !isAssigned; });
                await showView('detail');
                window.scrollTo(0, 0);
                if (isAssigned) updateReviewPreview();
              }

              function toast(message) { const value = $('#toast'); value.textContent = message; value.hidden = false; window.setTimeout(() => { value.hidden = true; }, 1800); }

              async function saveReview() {
                const transaction = state.activeTransaction; if (!transaction) return;
                const aggregationExcluded = $('#aggregation-excluded').checked;
                const performance = aggregationExcluded ? null : document.querySelector('input[name="performance"]:checked')?.value || null;
                if (!aggregationExcluded && !performance) { showError(new Error('실적 인정 또는 제외를 선택해 주세요.')); return; }
                const benefitIds = aggregationExcluded ? [] : $$('#detail-benefits input:checked').map(input => input.value);
                $('#detail-save').disabled = true;
                try {
                  await api(`/api/v1/transactions/${transaction.id}`, { method: 'PATCH', body: JSON.stringify({
                    review: { performance, benefitIds, memo: $('#detail-memo').value },
                    aggregationExcluded, onlyIfUnreviewed: transaction.reviewStatus === 'unreviewed'
                  }) });
                  toast('저장했습니다'); await showView(state.returnView);
                } finally {
                  if (state.activeTransaction === transaction) $('#detail-save').disabled = false;
                }
              }

              async function deleteTransaction() {
                const transaction = state.activeTransaction; if (!transaction) return;
                const confirmed = window.confirm('이 거래와 받은 문자 원문을 삭제할까요? 삭제한 내역은 복구할 수 없습니다.');
                if (!confirmed) return;
                await api(`/api/v1/transactions/${transaction.id}`, { method: 'DELETE' });
                state.activeTransaction = null;
                toast('거래를 삭제했습니다');
                await showView(state.returnView);
              }

              \#(CandidateCardSimulationWeb.script)

              $$('.cp-nav button').forEach(button => button.addEventListener('click', () => {
                if (button.dataset.view === 'inbox') { state.selectedCardId = null; $('#card-selector').value = ''; setCardNavigationVisible(false); }
                showView(button.dataset.view).catch(showError);
              }));
              $('#card-selector').addEventListener('change', async event => {
                state.selectedCardId = event.target.value || null; state.month = currentMonth; setCardNavigationVisible(Boolean(state.selectedCardId));
                await showView(state.selectedCardId ? 'dashboard' : 'inbox');
              });
              $$('[data-month-step]').forEach(button => button.addEventListener('click', async () => {
                const next = shiftedMonth(state.month, Number(button.dataset.monthStep));
                state.month = clampedMonth(next);
                closeMonthPickers();
                if (state.view === 'dashboard') await loadDashboard();
                if (state.view === 'transactions') await loadTransactions();
              }));
              $$('[data-period-picker-trigger]').forEach(trigger => trigger.addEventListener('click', () => {
                openMonthPicker(trigger.closest('[data-period-control]'));
              }));
              $$('[data-year-step]').forEach(button => button.addEventListener('click', () => {
                const earliestYear = Number(earliestMonth.slice(0, 4));
                const currentYear = Number(currentMonth.slice(0, 4));
                visiblePickerYear = Math.min(currentYear, Math.max(earliestYear, visiblePickerYear + Number(button.dataset.yearStep)));
                renderMonthPickers();
              }));
              document.addEventListener('click', event => {
                if (!event.target.closest('[data-period-control]')) closeMonthPickers();
              });
              document.addEventListener('keydown', event => {
                if (event.key === 'Escape') closeMonthPickers({ restoreFocus: true });
              });
              $$('.cp-filter button').forEach(button => button.addEventListener('click', async () => {
                state.filter = button.dataset.filter; $$('.cp-filter button').forEach(value => value.setAttribute('aria-pressed', String(value === button))); await loadTransactions();
              }));
              prepareOffsetInput($('#setting-performance-offset'));
              prepareOffsetInput($('#setting-current-performance-offset'));
              $('#settings-form').addEventListener('submit', async event => {
                event.preventDefault();
                const offsetInputs = $$('[data-offset-input]');
                const offsetValues = new Map();
                let firstInvalidInput = null;
                offsetInputs.forEach(input => {
                  const value = validateOffsetInput(input);
                  if (value === null) firstInvalidInput ||= input;
                  else offsetValues.set(input, value);
                });
                if (firstInvalidInput) {
                  firstInvalidInput.focus();
                  return showError(new Error('오프셋은 원 단위 정수로 입력해 주세요.'));
                }
                try {
                  const body = { displayName: $('#setting-name').value, lastFour: $('#setting-last-four').value };
                  const data = await api(`/api/v1/cards/${state.selectedCardId}`, { method: 'PUT', body: JSON.stringify(body) });
                  const benefitOffsets = offsetInputs.filter(input => input.dataset.benefitId).map(input => ({ benefitId: input.dataset.benefitId, offsetAmount: offsetValues.get(input) }));
                  const previousMonth = shiftedMonth(currentMonth, -1);
                  await api(`/api/v1/cards/${state.selectedCardId}/monthly-offsets?month=${previousMonth}`, { method: 'PUT', body: JSON.stringify({ performanceOffsetAmount: offsetValues.get($('#setting-performance-offset')), benefitOffsets: state.settingsPreviousOffsets?.benefitOffsets || [] }) });
                  await api(`/api/v1/cards/${state.selectedCardId}/monthly-offsets?month=${currentMonth}`, { method: 'PUT', body: JSON.stringify({ performanceOffsetAmount: offsetValues.get($('#setting-current-performance-offset')), benefitOffsets }) });
                  state.cards = state.cards.map(value => value.id === data.card.id ? data.card : value); await loadCards(); $('#card-selector').value = state.selectedCardId; clearError(); toast('카드 설정을 저장했습니다');
                } catch (error) {
                  showError(error);
                }
              });
              $('#suggestion-open').addEventListener('click', () => setInboxSelecting(true, true));
              $('#suggestion-save').addEventListener('click', () => {
                if (!state.reviewingSuggestions) return;
                submitBatch(suggestionReviewItems(selectedInboxTransactions()), true).catch(showError);
              });
              $('#inbox-select-toggle').addEventListener('click', () => setInboxSelecting(!state.selecting));
              $('#inbox-select-all').addEventListener('change', event => {
                state.selectedIds = event.target.checked ? new Set(selectableInboxTransactions().map(value => value.id)) : new Set();
                renderInbox();
              });
              $$('input[name="bulk-performance"]').forEach(input => input.addEventListener('change', updateBulkSaveState));
              $('#bulk-open').addEventListener('click', () => setBulkSheetOpen(true));
              $('#bulk-cancel').addEventListener('click', () => setBulkSheetOpen(false));
              $('#bulk-backdrop').addEventListener('click', () => setBulkSheetOpen(false));
              document.addEventListener('keydown', event => {
                if (event.key === 'Escape' && state.bulkSheetOpen) setBulkSheetOpen(false);
              });
              $('#bulk-save').addEventListener('click', () => saveBulkReview().catch(showError));
              $('#aggregation-excluded').addEventListener('change', updateReviewPreview);
              $$('input[name="performance"]').forEach(input => input.addEventListener('change', updateReviewPreview));
              $('#detail-save').addEventListener('click', () => saveReview().catch(showError));
              $('#detail-delete').addEventListener('click', () => deleteTransaction().catch(showError));
              $('#detail-cancel').addEventListener('click', () => showView(state.returnView).catch(showError));
              $('#detail-back').addEventListener('click', () => showView(state.returnView).catch(showError));

              loadCards().then(() => { setCardNavigationVisible(false); return showView('inbox'); }).catch(showError);
            })();
          </script>
        </body>
        </html>
        """#
    }

    private static func htmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
