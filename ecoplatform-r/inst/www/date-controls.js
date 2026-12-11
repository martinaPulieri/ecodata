(function () {
  'use strict';
  var pending = false;

  function disable(id, disabled) {
    var input = document.getElementById(id);
    if (!input) return;
    if (input.selectize) {
      if (input.selectize.isDisabled !== disabled) {
        input.selectize[disabled ? 'disable' : 'enable']();
      }
    } else if (input.disabled !== disabled) {
      input.disabled = disabled;
    }
  }

  function sync() {
    pending = false;
    document.querySelectorAll('[data-date-field-structure]').forEach(function (cell) {
      var structure = document.getElementById(cell.dataset.dateFieldStructure);
      disable(cell.dataset.dateFieldInput, !structure || structure.value !== 'single');
    });
    document.querySelectorAll('[data-date-components]').forEach(function (group) {
      var ready = group.dataset.dateComponents.split('|').every(function (id) {
        var field = document.getElementById(id);
        return field && field.value !== '';
      });
      disable(group.dataset.componentFormat, !ready);
    });
    document.querySelectorAll('[data-date-century]').forEach(function (group) {
      var data = group.dataset;
      var format = document.getElementById(data.formatInput);
      var policy = document.getElementById(data.policyInput);
      var available = data.available === 'true';
      var shortYear = available && format && data.shortPatterns.split('|').indexOf(format.value) !== -1;
      var enabled = Boolean(shortYear);
      var mode = policy ? policy.value : 'unspecified';
      disable(data.policyInput, !enabled);
      disable(data.baseInput, !enabled || mode !== 'fixed');
      disable(data.cutoffInput, !enabled || mode !== 'cutoff');
      var help = group.querySelector('[data-date-century-help]');
      if (help) {
        help.textContent = !available ? 'Select a date field first.' : !enabled
          ? 'Century settings apply to two-digit year formats (YY).'
          : mode === 'unspecified'
            ? 'No century will be inferred. Calendar assessment remains Not fully assessable.'
            : 'Original values remain unchanged.';
      }
    });
  }

  function schedule() {
    if (pending) return;
    pending = true;
    window.requestAnimationFrame(sync);
  }

  // Binding and output updates can mount controls without a user change.
  // Enabling/disabling never changes values, including inactive draft values.
  window.jQuery(document).on('change.ecodataDateControls shiny:bound.ecodataDateControls shiny:value.ecodataDateControls', schedule);
  schedule();
})();
