(function () {
  function apply(root) {
    var scope = root._guidedScope || {};
    var available = root.dataset.guidedAvailable === 'true';
    var locked = root.dataset.guidedLocked === 'true';
    var layout = root.querySelector('.guided-review-layout');
    if (layout) layout.hidden = !available;
    root.querySelectorAll('[data-guided-family]').forEach(function (el) {
      el.hidden = locked || !available || el.dataset.guidedFamily !== scope.family;
    });
    root.querySelectorAll('[data-guided-date-table]').forEach(function (el) {
      el.hidden = scope.family !== 'dates' || el.dataset.guidedDateTable !== String(scope.table);
    });
    root.querySelectorAll('[data-guided-date-field]').forEach(function (el) {
      el.hidden = scope.family === 'dates' && scope.field !== 'setup' && el.dataset.guidedDateField !== String(scope.field);
    });
  }
  Shiny.addCustomMessageHandler('ecodata-guided-review', function (message) {
    var root = document.getElementById(message.root);
    if (!root) return;
    var changed = JSON.stringify(root._guidedScope) !== JSON.stringify(message.scope) || root.dataset.guidedAvailable !== String(message.available);
    root._guidedScope = message.scope;
    root.dataset.guidedAvailable = String(message.available);
    root.dataset.guidedLocked = String(message.locked);
    if (!root._guidedObserver) {
      root._guidedObserver = new MutationObserver(function () { apply(root); });
      root._guidedObserver.observe(root, {childList:true, subtree:true});
    }
    apply(root);
    // Native hidden changes must notify Shiny so suspended form outputs resume.
    if (changed) $(root).trigger('shown');
  });
})();
