/* FinFlow Phase 1 design-QA preview. This file is not part of the iOS app. */
(function () {
  'use strict';

  const phone = document.getElementById('phone');
  const params = new URLSearchParams(window.location.search);
  const embed = params.get('embed') === '1';
  const initialTheme = params.get('theme') === 'dark' ? 'dark' : 'light';

  function $(selector, root = document) {
    return root.querySelector(selector);
  }
  function $all(selector, root = document) {
    return Array.from(root.querySelectorAll(selector));
  }

  // Icons: generated Lucide symbols, injected as an inline sprite so the preview works offline.
  const spriteHost = document.getElementById('iconSprite');
  if (spriteHost && window.FINFLOW_ICONS) {
    spriteHost.innerHTML = window.FINFLOW_ICONS;
  }

  if (embed) {
    document.body.classList.add('embed', 'no-anim');
  }
  phone.setAttribute('data-theme', initialTheme);
  document.body.setAttribute('data-embed-theme', initialTheme);

  const width = Number(params.get('w'));
  const height = Number(params.get('h'));
  if (Number.isFinite(width) && width >= 320) phone.style.width = `${width}px`;
  if (Number.isFinite(height) && height >= 480) phone.style.height = `${height}px`;

  const homeScroll = $('#homeScroll');
  const topbar = $('.topbar');
  const placeholder = $('#placeholder');
  const placeholderNav = $('#placeholderNav');
  const placeholderTitle = $('#placeholderTitle');
  const placeholderText = $('#placeholderText');
  const placeholderIcon = $('#placeholderIcon');
  const dockTabs = $all('.dock-tab');
  const addSheet = $('#addSheet');
  const pulseSheet = $('#pulseSheet');
  const scrim = $('#scrim');
  const hideButton = $('#hideButton');
  const eyeOpen = $('.eye-open', hideButton);
  const eyeClosed = $('.eye-closed', hideButton);
  const saveLabel = $('#saveLabel');
  const amountCaption = $('#amountCaption');
  const accountCaption = $('#accountCaption');
  const categoryBlock = $('#categoryBlock');
  const expenseAccountBlock = $('#expenseAccountBlock');
  const transferAccountBlock = $('#transferAccountBlock');
  const typeOptions = $all('.type-option');
  const amountInput = $('#amountInput');
  const saveButton = $('#saveButton');
  const categoryRow = $('.category-row', categoryBlock);

  const expenseTilesHTML = categoryRow.innerHTML;
  const incomeTilesHTML = `
    <button class="cat-tile active" style="--tint:#10B981;">
      <span class="cat-icon"><svg class="icon"><use href="#i-banknote"></use></svg></span>
      <span class="cat-name">工资收入</span>
    </button>
    <button class="cat-tile" style="--tint:#F59E0B;">
      <span class="cat-icon"><svg class="icon"><use href="#i-gift"></use></svg></span>
      <span class="cat-name">奖金补贴</span>
    </button>
    <button class="cat-tile" style="--tint:#6366F1;">
      <span class="cat-icon"><svg class="icon"><use href="#i-briefcase"></use></svg></span>
      <span class="cat-name">兼职收入</span>
    </button>
    <button class="cat-tile" style="--tint:#16A34A;">
      <span class="cat-icon"><svg class="icon"><use href="#i-chart-column"></use></svg></span>
      <span class="cat-name">投资收益</span>
    </button>
    <button class="cat-tile" style="--tint:#14B8A6;">
      <span class="cat-icon"><svg class="icon"><use href="#i-wallet"></use></svg></span>
      <span class="cat-name">生活费</span>
    </button>`;

  // The browser mirror keeps a tiny in-memory ledger so the add flow can be
  // exercised. These values are intentionally not persisted; this is not the app.
  let previewTotal = 28560;
  let previewIncome = 8500;
  let previewExpense = 3240;
  let currentKind = 'expense';
  let currentRange = 'sevenDays';

  const placeholderData = {
    transactions: {
      nav: '账单',
      title: '账单',
      icon: 'receipt',
      text: '完整账单列表、日历记账、筛选与编辑将在第二阶段接入。现在可以在首页查看最近交易并记录新账单。'
    },
    statistics: {
      nav: '统计',
      title: '统计',
      icon: 'chart-pie',
      text: '分类占比、趋势对比和月度报告将在第三阶段接入真实账单数据。'
    },
    profile: {
      nav: '我的',
      title: '我的',
      icon: 'user',
      text: '账户、分类、预算与数据管理将在后续阶段逐步开放。当前所有数据仅保存在本机。'
    }
  };

  // Seed-derived trend data. Values in CNY, grouped by day.
  const trendData = {
    sevenDays: {
      subtitle: '近 7 天支出',
      total: 957,
      values: [62, 0, 48, 180, 386, 126, 155],
      labels: ['周五', '周六', '周日', '周一', '周二', '周三', '周四']
    },
    thirtyDays: {
      subtitle: '近 30 天支出',
      total: 6440,
      values: [
        0, 500, 0, 700, 280, 400, 0, 300, 0, 400,
        0, 320, 0, 0, 300, 0, 0, 0, 0, 0,
        0, 2200, 83, 62, 0, 48, 180, 386, 126, 155
      ],
      labels: [
        '11/11', '', '', '', '', '11/16', '', '', '', '',
        '11/21', '', '', '', '', '11/26', '', '', '', '',
        '12/1', '', '', '', '', '12/6', '', '', '', ''
      ]
    },
    month: {
      subtitle: '本月支出',
      total: 3240,
      values: [0, 2200, 83, 62, 0, 48, 180, 386, 126, 155],
      labels: ['12/1', '', '', '12/4', '', '', '12/7', '', '', '12/10']
    }
  };

  const chartBars = $('#chartBars');
  const chartLabels = $('#chartLabels');
  const trendSub = $('#trendSub');
  const trendTotal = $('#trendTotal');
  const rangeOptions = $all('.range-option');

  function formatMoney(value) {
    return '¥' + Number(value).toLocaleString('en-US', {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    });
  }

  let amountsHidden = false;

  function applyAmountVisibility() {
    $all('.money', phone).forEach((element) => {
      if (!element.dataset.raw) element.dataset.raw = element.textContent.trim();
      element.textContent = amountsHidden ? '••••••' : element.dataset.raw;
    });
    eyeOpen.classList.toggle('hidden', amountsHidden);
    eyeClosed.classList.toggle('hidden', !amountsHidden);
    hideButton.setAttribute('aria-label', amountsHidden ? '显示金额' : '隐藏金额');
  }

  function toggleAmounts() {
    amountsHidden = !amountsHidden;
    phone.classList.toggle('hide-amounts', amountsHidden);
    applyAmountVisibility();
  }

  function sanitizeAmountInput(value) {
    let result = '';
    let hasSeparator = false;
    let fractionalDigits = 0;
    let integerDigits = 0;

    for (const character of String(value)) {
      if (character >= '0' && character <= '9') {
        if (hasSeparator) {
          if (fractionalDigits >= 2) continue;
          fractionalDigits += 1;
        } else {
          if (integerDigits >= 9) continue;
          integerDigits += 1;
        }
        result += character;
      } else if ((character === '.' || character === ',' || character === '。') && !hasSeparator) {
        if (!result) result = '0';
        hasSeparator = true;
        result += '.';
      }
    }
    return result;
  }

  function amountValue() {
    const amount = Number(amountInput.value);
    return Number.isFinite(amount) && amount > 0 ? Math.round(amount * 100) / 100 : 0;
  }

  function updateSaveState() {
    const enabled = amountValue() > 0;
    saveButton.disabled = !enabled;
    saveButton.setAttribute('aria-disabled', enabled ? 'false' : 'true');
  }

  function setMoney(element, raw) {
    if (!element) return;
    element.dataset.raw = raw;
    element.textContent = amountsHidden ? '••••••' : raw;
  }

  function formatSigned(value) {
    if (value > 0) return '+' + formatMoney(value);
    if (value < 0) return '−' + formatMoney(Math.abs(value));
    return formatMoney(0);
  }

  function formatNet(value) {
    return value < 0 ? '−' + formatMoney(Math.abs(value)) : formatMoney(value);
  }

  function refreshHomeAmounts() {
    const net = previewIncome - previewExpense;
    const rate = previewIncome > 0 ? (net / previewIncome) * 100 : 0;

    setMoney($('.balance-amount', phone), formatNet(previewTotal));
    setMoney($('.delta-pill strong', phone), formatSigned(net));
    setMoney($('.balance-stats .stat-value.income', phone), formatMoney(previewIncome));
    setMoney($('.balance-stats .stat-value.expense', phone), formatMoney(previewExpense));
    setMoney($all('.balance-stats .stat-value', phone)[2], formatNet(net));
    setMoney($('.metric-value.income', phone), formatMoney(previewIncome));
    setMoney($('.metric-value.expense', phone), formatMoney(previewExpense));
    setMoney($('.metric-value.net', phone), formatNet(net));
    setMoney($('.savings-value', phone), (rate >= 0 ? '' : '−') + Math.abs(rate).toFixed(1) + '%');
    const progress = $('.progress > span', phone);
    if (progress) progress.style.width = Math.min(100, Math.max(0, rate)).toFixed(1) + '%';
  }

  function prependLedgerRow(kind, amount) {
    const card = $('section[aria-label="最近交易"] .recent-card', phone);
    if (!card) return;

    const activeCategory = $('.cat-tile.active .cat-name', categoryRow);
    let title = activeCategory ? activeCategory.textContent.trim() : '其他支出';
    let meta = '今天 · 招行储蓄卡';
    let icon = 'utensils';
    let tint = '#F97316';
    let amountClass = 'expense';
    let amountText = '−' + formatMoney(amount);

    if (kind === 'income') {
      title = activeCategory ? activeCategory.textContent.trim() : '其他收入';
      icon = 'banknote';
      tint = '#10B981';
      amountClass = 'income';
      amountText = '+' + formatMoney(amount);
    } else if (kind === 'transfer') {
      title = '账户转账';
      meta = '今天 · 招行储蓄卡 → 微信钱包';
      icon = 'arrow-left-right';
      tint = '#6366F1';
      amountClass = 'transfer';
      amountText = formatMoney(amount);
    }

    const row = document.createElement('div');
    row.innerHTML = `
      <button class="txn">
        <span class="txn-icon" style="--tint:${tint};"><svg class="icon"><use href="#i-${icon}"></use></svg></span>
        <span class="txn-main">
          <span class="txn-title"></span>
          <span class="txn-meta"></span>
        </span>
        <span class="txn-amount ${amountClass} money"></span>
      </button>
      <div class="row-rule"></div>`;
    $('.txn-title', row).textContent = title;
    $('.txn-meta', row).textContent = meta;
    setMoney($('.txn-amount', row), amountText);
    card.prepend(row);

    const rows = $all('.txn', card);
    if (rows.length > 6) {
      const last = rows[rows.length - 1];
      const previous = last.previousElementSibling;
      if (previous && previous.classList.contains('row-rule')) previous.remove();
      last.remove();
    }
  }

  function savePreviewEntry() {
    const amount = amountValue();
    if (!amount) return;

    if (currentKind === 'expense') {
      previewTotal -= amount;
      previewExpense += amount;
      trendData.sevenDays.values[trendData.sevenDays.values.length - 1] += amount;
      trendData.sevenDays.total += amount;
      trendData.thirtyDays.values[trendData.thirtyDays.values.length - 1] += amount;
      trendData.thirtyDays.total += amount;
      trendData.month.values[trendData.month.values.length - 1] += amount;
      trendData.month.total += amount;
    } else if (currentKind === 'income') {
      previewTotal += amount;
      previewIncome += amount;
    }

    prependLedgerRow(currentKind, amount);
    refreshHomeAmounts();
    renderTrend(currentRange);
    closeSheets();
    amountInput.value = '';
    updateSaveState();
  }

  function renderTrend(range) {
    currentRange = range;
    const data = trendData[range] || trendData.sevenDays;
    const max = Math.max(...data.values, 1);
    const dense = data.values.length > 14;

    chartBars.innerHTML = data.values.map((value) => {
      const percent = Math.max(0, (value / max) * 100);
      return `<div class="bar-col"><div class="bar" style="height:${percent.toFixed(2)}%"></div></div>`;
    }).join('');
    chartLabels.innerHTML = data.labels.map((label) => `<span>${label}</span>`).join('');
    chartBars.classList.toggle('dense', dense);
    chartLabels.classList.toggle('dense', dense);

    trendSub.textContent = data.subtitle;
    trendTotal.dataset.raw = formatMoney(data.total);
    trendTotal.textContent = amountsHidden ? '••••••' : trendTotal.dataset.raw;

    rangeOptions.forEach((button) => {
      const active = button.dataset.range === range;
      button.classList.toggle('active', active);
      button.setAttribute('aria-selected', active ? 'true' : 'false');
    });
  }

  function closeSheets() {
    addSheet.classList.remove('open');
    addSheet.setAttribute('aria-hidden', 'true');
    pulseSheet.classList.remove('open');
    pulseSheet.setAttribute('aria-hidden', 'true');
    scrim.classList.remove('open');
  }

  function setSheetKind(kind) {
    currentKind = kind;
    typeOptions.forEach((button) => {
      const active = button.dataset.kind === kind;
      button.classList.toggle('active', active);
      button.setAttribute('aria-selected', active ? 'true' : 'false');
    });

    const isTransfer = kind === 'transfer';
    categoryBlock.classList.toggle('hidden', isTransfer);
    expenseAccountBlock.classList.toggle('hidden', isTransfer);
    transferAccountBlock.classList.toggle('hidden', !isTransfer);

    if (!isTransfer) {
      const target = kind === 'income' ? 'income' : 'expense';
      if (categoryRow.dataset.kind !== target) {
        categoryRow.innerHTML = target === 'income' ? incomeTilesHTML : expenseTilesHTML;
        categoryRow.dataset.kind = target;
      }
    }

    amountCaption.textContent = isTransfer ? '转账金额' : '金额';
    accountCaption.textContent = kind === 'income' ? '收入账户' : '支出账户';
    saveLabel.textContent = isTransfer
      ? '保存转账'
      : kind === 'income'
        ? '保存收入'
        : '保存支出';
    saveButton.setAttribute('aria-label', saveLabel.textContent);
    updateSaveState();
  }

  function openAdd(kind) {
    const targetKind = ['expense', 'income', 'transfer'].includes(kind) ? kind : 'expense';
    closeSheets();
    const presetAmount = params.get('amount');
    amountInput.value = presetAmount ? sanitizeAmountInput(presetAmount) : '';
    setSheetKind(targetKind);
    addSheet.classList.add('open');
    addSheet.setAttribute('aria-hidden', 'false');
    scrim.classList.add('open');
    const scroller = $('.sheet-scroll', addSheet);
    if (scroller) scroller.scrollTop = 0;
  }

  function openPulse() {
    closeSheets();
    pulseSheet.classList.add('open');
    pulseSheet.setAttribute('aria-hidden', 'false');
    scrim.classList.add('open');
  }

  function setTab(tab) {
    closeSheets();
    const known = tab === 'home' || Object.prototype.hasOwnProperty.call(placeholderData, tab);
    if (!known) return;

    dockTabs.forEach((button) => {
      button.classList.toggle('active', button.dataset.tab === tab);
    });

    if (tab === 'home') {
      placeholder.classList.remove('show');
      placeholder.setAttribute('aria-hidden', 'true');
      topbar.classList.remove('hidden');
      return;
    }

    const data = placeholderData[tab];
    placeholderNav.textContent = data.nav;
    placeholderTitle.textContent = data.title;
    placeholderText.textContent = data.text;
    placeholderIcon.innerHTML = `<svg class="icon"><use href="#i-${data.icon}"></use></svg>`;
    placeholder.classList.add('show');
    placeholder.setAttribute('aria-hidden', 'false');
    topbar.classList.add('hidden');
  }

  phone.addEventListener('click', (event) => {
    const target = event.target instanceof Element ? event.target : null;
    if (!target) return;

    if (target.closest('#saveButton')) {
      savePreviewEntry();
      return;
    }
    if (target.closest('#scrim')) {
      closeSheets();
      return;
    }
    if (target.closest('[data-close-sheet]')) {
      closeSheets();
      return;
    }
    if (target.closest('#addButton')) {
      openAdd('expense');
      return;
    }
    if (target.closest('#hideButton')) {
      toggleAmounts();
      return;
    }
    if (target.closest('#pulseButton')) {
      openPulse();
      return;
    }

    const addKind = target.closest('[data-add-kind]');
    if (addKind) {
      openAdd(addKind.dataset.addKind);
      return;
    }

    const tabTrigger = target.closest('[data-tab]');
    if (tabTrigger) {
      setTab(tabTrigger.dataset.tab);
      return;
    }

    const typeOption = target.closest('.type-option');
    if (typeOption) {
      setSheetKind(typeOption.dataset.kind);
      return;
    }

    const catTile = target.closest('.cat-tile');
    if (catTile) {
      const row = catTile.closest('.category-row');
      $all('.cat-tile', row).forEach((tile) => tile.classList.toggle('active', tile === catTile));
      return;
    }

    const rangeOption = target.closest('.range-option');
    if (rangeOption) {
      renderTrend(rangeOption.dataset.range);
    }
  });

  amountInput.addEventListener('input', () => {
    const sanitised = sanitizeAmountInput(amountInput.value);
    if (sanitised !== amountInput.value) amountInput.value = sanitised;
    updateSaveState();
  });

  // Initial state.
  renderTrend('sevenDays');
  applyAmountVisibility();
  setSheetKind('expense');
  updateSaveState();

  if (params.get('hide') === '1') {
    amountsHidden = true;
    phone.classList.add('hide-amounts');
    applyAmountVisibility();
  }

  const view = params.get('view');
  const kind = params.get('kind');
  if (view === 'add') {
    openAdd(kind || 'expense');
  } else if (view === 'pulse') {
    openPulse();
  } else if (view && view !== 'home') {
    setTab(view);
  }
})();
