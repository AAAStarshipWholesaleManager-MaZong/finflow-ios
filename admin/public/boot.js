// Runs before first paint so the chosen appearance never flashes.
(function () {
  try {
    var preference = localStorage.getItem('finflow.console.theme') || 'system';
    var dark = preference === 'dark' ||
      (preference === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches);
    document.documentElement.dataset.theme = dark ? 'dark' : 'light';
    document.documentElement.dataset.themePreference = preference;
  } catch (error) {
    document.documentElement.dataset.theme = 'dark';
  }
})();
