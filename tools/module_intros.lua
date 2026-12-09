-- Opening documentation of each generated Tier 2 module (tools/gen_cui_bindings.lua).
return {
  controls = {
    summary = "Basics, actions, selection and feedback components.",
    text = "Text, buttons, toggles, chips, badges, alerts, progress and loading indicators, plus the action " ..
      "widgets (confirm, hold, split buttons, toolbars of choices). Every option field is an optional named " ..
      "parameter; out-parameters come back as extra results.",
  },
  inputs = {
    summary = "Text inputs, number fields and pickers.",
    text = "Single and multi-line fields over `cui.TextBuffer`, number and money fields, sliders, " ..
      "selects, and the date, time, color, file and emoji pickers.",
  },
  overlay = {
    summary = "Dialogs, sheets, popovers, menus, tooltips and toasts.",
    text = "Conditional scopes (`begin_dialog`, `begin_popover`, `begin_menu`, ...) are ended only when " ..
      "`begin_*` returned true; the closure forms (`dialog { body = ... }`) do that for you.",
  },
  navigation = {
    summary = "Tabs, breadcrumbs, pagination, sidebars, menu bars, toolbars and status bars.",
    text = "Navigation chrome around an app: tab strips, steppers, command palettes and the app-chrome scopes.",
  },
  data = {
    summary = "Tables, data grids, tree tables, lists, code, logs, terminals and diffs.",
    text = "Data display components. Large tables are virtualized: build only the rows in the visible range " ..
      "each begin call returns.",
  },
  charts = {
    summary = "Line, bar, donut, radar, scatter, heatmap and the other charts.",
    text = "Charts take arrays of records (`cui.Series`, `cui.VizItem`, ...) copied into the frame for the " ..
      "frame they are drawn in.",
  },
  planning = {
    summary = "Calendars, gantt charts, kanban boards, node editors and boards.",
    text = "Planning surfaces; kanban, node editor and board are scope families (begin/end pairs or the " ..
      "closure forms).",
  },
  devtools = {
    summary = "Inspectors, request bars, query builders, regex testers, flame graphs and traces.",
    text = "Developer-tool components. The helpers without a Context (`cron_next`, `query_text`, " ..
      "`regex_search`, ...) are plain functions that allocate their temporaries on the Titan heap.",
  },
  ai = {
    summary = "Chat messages, composers, reasoning traces, tool calls and model pickers.",
    text = "Components for AI interfaces.",
  },
  instruments = {
    summary = "Instruments and canvas tools: dot-matrix charts, event tracks, readouts and toolbars.",
    text = "Instrument components and the canvas tool palette (toolbar buttons, presence, selection bars).",
  },
  social = {
    summary = "Avatars, reactions, comments, media and motion effects.",
    text = "Social and media components, plus the motion and text effects.",
  },
}
