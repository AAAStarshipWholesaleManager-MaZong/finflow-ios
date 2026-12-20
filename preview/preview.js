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

  function renderTrend(range) {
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
    typeOptions.forEach((button) => {
      const active = button.dataset.kind === kind;
      button.classList.toggle('active', active);
      button.setAttribute('aria-selected', active ? 'true' : 'false');
    });

    const isTransfer = kind === 'transfer';
    categoryBlock.classList.toggle('hidden', isTransfer);
    expenseAccountBlock.classList.toggle('hidden', isTransfer);
    transferAccountBlock.classList.toggle('hidden', !isTransfer);

    amountCaption.textContent = isTransfer ? '转账金额' : '金额';
    accountCaption.textContent = kind === 'income' ? '收入账户' : '支出账户';
    saveLabel.textContent = isTransfer
      ? '保存转账'
      : kind === 'income'
        ? '保存收入'
        : '保存支出';
    const saveButton = $('.save-button');
    if (saveButton) saveButton.setAttribute('aria-label', saveLabel.textContent);
  }

  function openAdd(kind) {
    const targetKind = ['expense', 'income', 'transfer'].includes(kind) ? kind : 'expense';
    closeSheets();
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

  // Initial state.
  renderTrend('sevenDays');
  applyAmountVisibility();
  setSheetKind('expense');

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
