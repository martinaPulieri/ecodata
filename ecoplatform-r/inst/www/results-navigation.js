(function () {
  Shiny.addCustomMessageHandler('ecodata-results-top', function (message) {
    var tabset = document.getElementById(message.tabset);
    var results = tabset && tabset.querySelector('[data-value="results"]');
    if (!results) return;

    function scrollToTop() {
      window.requestAnimationFrame(function () {
        window.scrollTo({ top: 0, left: 0, behavior: 'instant' });
      });
    }

    var link = window.jQuery(results);
    link.off('shown.bs.tab.ecodataResultsTop');
    if (results.classList.contains('active') || results.getAttribute('aria-selected') === 'true') {
      scrollToTop();
    } else {
      link.one('shown.bs.tab.ecodataResultsTop', scrollToTop);
    }
  });
}());
