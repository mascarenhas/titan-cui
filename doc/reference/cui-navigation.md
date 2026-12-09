# `cui.navigation`

Tabs, breadcrumbs, pagination, sidebars, menu bars, toolbars and status bars.

Navigation chrome around an app: tab strips, steppers, command palettes and the app-chrome scopes.

```titan signature
local navigation = import "cui.navigation"
```

This page is generated from CUI 1.5.0 (`gen/cui-api.json`, `gen/cui-abi.json`) by `tools/gen_cui_bindings.lua`. Every option is an optional named parameter; out-parameters come back as extra results after the C return value. Indexes are 1-based (0 = none) unless a parameter says otherwise.

Each function lists its *wrapper result allocations*: the Titan heap objects the binding creates for its results (returned arrays, strings and result records) and, for the functions without a `ui`, its temporary owned C arrays. They do not include CUI's own frame-arena and widget-state memory, the native storage of open scopes and callbacks, or what your callbacks allocate.

## Records

### `DocTab`

Document tabs: editor style tabs. Clicking selects (`selected` is updated), the x or a middle click asks to close, dragging reorders, and the strip scrolls sideways when the tabs do not fit. A dirty tab shows a dot that turns into the close button under the pointer. The selected tab is filled with the surface color so it joins the content below; the strip itself has no fill, like the other bars. Tabs keep their state by title, so give two tabs with the same name a key: "main.c##src". The component never removes or moves your tabs itself: it reports a close or a move in the result and you apply it (selection already follows a move). With keyboard focus on the strip, Left and Right select, Home and End jump, Shift+Left/Right move the tab and Delete closes it. With `shortcuts` set it also answers Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+PageUp/Down and Ctrl+W (Cmd+W on macOS) from anywhere in the window.

```titan signature
record DocTab
  title: string?
  icon: string?
  tooltip: string?
  dirty: boolean
end
```

C: `cui_doc_tab` (`include/cui/cui.h`)

### `DocTabsResult`

C struct `navigation.DocTabsResult`.

```titan signature
record DocTabsResult
  changed: boolean
  close: integer
  move_from: integer
  move_to: integer
end
```

C: `cui_doc_tabs_result` (`include/cui/cui.h`)

### `TocItem`

Table of contents for a scroll area: highlights the section in view on a progress rail, and scrolls to a section when clicked. Put navigation.toc_anchor(ui, "anchor") at each heading inside the scroll area, and call navigation.toc in the same scope as the scroll area. Returns the active index.

```titan signature
record TocItem
  title: string?
  anchor: string?
  level: integer?
end
```

C: `cui_toc_item` (`include/cui/cui.h`)

## Functions

### `breadcrumb`

Ancestor links, which show keyboard focus.

```titan signature
function breadcrumb(ui: cui.Context, items: {string}): integer
```

Returns: the clicked ancestor (1-based), or `0`.

C: `cui_breadcrumb` (`cui.h`). Wrapper result allocations: none.

### `doc_tabs`

CUI component.

```titan signature
function doc_tabs(ui: cui.Context, id: string, tabs: {DocTab}, selected: integer?, shortcuts: boolean,
                  no_close: boolean, no_reorder: boolean, into: DocTabsResult?): (DocTabsResult, integer)
```

- `selected`: 1-based, `0` for none
- `shortcuts`: Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+PageUp/Down and Ctrl+W (Cmd+W on macOS) work from anywhere in the window
- `no_close`: tabs have no x and cannot be closed (middle click, Delete and Ctrl+W do nothing)
- `no_reorder`: tabs cannot be dragged or moved with Shift+Left/Right
- `into`: record to fill instead of a new one

Returns: what happened this frame (written into `into` when given); the updated `selected` (1-based, `0` for none).

C: `cui_doc_tabs_ex` (`cui.h`). Wrapper result allocations: a result record unless `into` is given.

### `dock_load`

CUI component.

```titan signature
function dock_load(ui: cui.Context, id: string, text: string): boolean
```

C: `cui_dock_load` (`cui.h`). Wrapper result allocations: none.

### `begin_dock_panel`

Returns true while the panel's content should be built; then call navigation.end_dock_panel. Call `end_dock_panel` only when it returns true.

```titan signature
function begin_dock_panel(ui: cui.Context, title: string, open: boolean?, open_cell: cui.Bool?, icon: string?,
                          dirty: boolean): (boolean, boolean)
```

- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `dirty`: unsaved changes: the panel's tab shows a dot in place of its x

Returns: the updated `open`.

C: `cui_dock_panel_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_dock_panel`

Ends the scope opened by `begin_dock_panel`.

```titan signature
function end_dock_panel(ui: cui.Context)
```

C: `cui_dock_panel_end` (`cui.h`). Wrapper result allocations: none.

### `dock_panel`

Returns true while the panel's content should be built; then call navigation.end_dock_panel. The closure form of `begin_dock_panel`/`end_dock_panel`: `body` runs only when the scope opens.

```titan signature
function dock_panel(ui: cui.Context, title: string, body: function(), open: boolean?, open_cell: cui.Bool?,
                    icon: string?, dirty: boolean): (boolean, boolean)
```

- `body`: builds the scope's content
- `open`: value form
- `open_cell`: persistent `open` (cell form)
- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `dirty`: unsaved changes: the panel's tab shows a dot in place of its x

Returns: the updated `open`.

C: `cui_dock_panel_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `dock_save`

Saved layout: one line, e.g. dock1 h0.22([*Scene tree,Assets],v0.7([*Viewport],[*Log,-Console])) h splits side by side and v stacks, the number is the first child's share, [..] is a leaf's tabs in order, * the selected tab, - a closed panel; a backslash escapes , [ ] ( ) and itself in names. navigation.dock_save returns the full length (as snprintf does) and writes what fits, or 0 when there is no layout. navigation.dock_load replaces the layout (and sets each panel's `open` from it on its next frame); names it does not know yet are kept for when they appear.

```titan signature
function dock_save(ui: cui.Context, id: string, buffer: cui.TextBuffer): integer
```

- `buffer`: edited in place

C: `cui_dock_save` (`cui.h`). Wrapper result allocations: none.

### `begin_dockspace`

Dockspace: an IDE style workspace that lays out your panels in a tree of resizable splits whose leaves hold one or more panels as document tabs. Always pair it with `end_dockspace`.

```titan signature
function begin_dockspace(ui: cui.Context, id: string, layout: string?, width: cui.Size?, height: cui.Size?,
                         min_panel_width: float?, min_panel_height: float?, shortcuts: boolean)
```

- `layout`: first run layout, in the navigation.dock_save format
- `width`: default fill
- `height`: default fill
- `min_panel_width`: default 120; splits stop here (and share what there is when too narrow)
- `min_panel_height`: default 96
- `shortcuts`: Ctrl+Tab, Ctrl+Shift+Tab and Ctrl+W act on the focused leaf

C: `cui_dockspace_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `end_dockspace`

Ends the scope opened by `begin_dockspace`.

```titan signature
function end_dockspace(ui: cui.Context)
```

C: `cui_dockspace_end` (`cui.h`). Wrapper result allocations: none.

### `dockspace`

Dockspace: an IDE style workspace that lays out your panels in a tree of resizable splits whose leaves hold one or more panels as document tabs. The closure form of `begin_dockspace`/`end_dockspace`.

```titan signature
function dockspace(ui: cui.Context, id: string, body: function(), layout: string?, width: cui.Size?,
                   height: cui.Size?, min_panel_width: float?, min_panel_height: float?, shortcuts: boolean)
```

- `body`: builds the scope's content
- `layout`: first run layout, in the navigation.dock_save format
- `width`: default fill
- `height`: default fill
- `min_panel_width`: default 120; splits stop here (and share what there is when too narrow)
- `min_panel_height`: default 96
- `shortcuts`: Ctrl+Tab, Ctrl+Shift+Tab and Ctrl+W act on the focused leaf

C: `cui_dockspace_begin_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_menu_bar`

Menu bar: File / Edit / View along the top of a window. Always pair it with `end_menu_bar`.

```titan signature
function begin_menu_bar(ui: cui.Context, id: string, no_border: boolean)
```

- `no_border`: Draws no border.

C: `cui_menu_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `end_menu_bar`

Ends the scope opened by `begin_menu_bar`.

```titan signature
function end_menu_bar(ui: cui.Context)
```

C: `cui_menu_bar_end` (`cui.h`). Wrapper result allocations: none.

### `menu_bar`

Menu bar: File / Edit / View along the top of a window. The closure form of `begin_menu_bar`/`end_menu_bar`.

```titan signature
function menu_bar(ui: cui.Context, id: string, body: function(), no_border: boolean)
```

- `body`: builds the scope's content
- `no_border`: Draws no border.

C: `cui_menu_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `begin_menu_bar_menu`

One menu of the bar. Call `end_menu_bar_menu` only when it returns true.

```titan signature
function begin_menu_bar_menu(ui: cui.Context, label: string, mnemonic: integer?, width: float?,
                             disabled: boolean): boolean
```

- `mnemonic`: letter that opens the menu with Alt; 0 uses the first letter or digit of the label
- `width`: Width in points; 0 uses the component's own.
- `disabled`: Greyed out, and takes no input.

C: `cui_menu_bar_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `end_menu_bar_menu`

Ends the scope opened by `begin_menu_bar_menu`.

```titan signature
function end_menu_bar_menu(ui: cui.Context)
```

C: `cui_menu_bar_menu_end` (`cui.h`). Wrapper result allocations: none.

### `menu_bar_menu`

One menu of the bar. The closure form of `begin_menu_bar_menu`/`end_menu_bar_menu`: `body` runs only when the scope opens.

```titan signature
function menu_bar_menu(ui: cui.Context, label: string, body: function(), mnemonic: integer?, width: float?,
                       disabled: boolean): boolean
```

- `body`: builds the scope's content
- `mnemonic`: letter that opens the menu with Alt; 0 uses the first letter or digit of the label
- `width`: Width in points; 0 uses the component's own.
- `disabled`: Greyed out, and takes no input.

C: `cui_menu_bar_menu_begin` (`cui.h`). Wrapper result allocations: none.

### `nav_item`

Sidebar navigation item with a gliding selection highlight shared by all items in the same group.

```titan signature
function nav_item(ui: cui.Context, label: string, icon: string?, badge: string?, selected: boolean,
                  group: string?): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `badge`: small text at the right edge of the item, e.g. a count
- `selected`: the current page: medium weight text, and the group's highlight glides to it
- `group`: items with the same group name share one highlight; `nil` puts them in one common group

C: `cui_nav_item_ex` (`cui.h`). Wrapper result allocations: none.

### `nav_section`

CUI component.

```titan signature
function nav_section(ui: cui.Context, title: string)
```

C: `cui_nav_section` (`cui.h`). Wrapper result allocations: none.

### `pagination`

Page buttons, which show keyboard focus; page is 0 based.

```titan signature
function pagination(ui: cui.Context, id: string, page_count: integer, page: integer?): (boolean, integer)
```

- `page`: 1-based, `0` for none

Returns: the updated `page` (1-based, `0` for none).

C: `cui_pagination` (`cui.h`). Wrapper result allocations: none.

### `begin_status_bar`

Status bar: a thin bar along the bottom of a window, with a hairline on top and no fill of its own (put it in a box with the background you want). Always pair it with `end_status_bar`.

```titan signature
function begin_status_bar(ui: cui.Context, id: string, no_border: boolean)
```

- `no_border`: Draws no border.

C: `cui_status_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `end_status_bar`

Ends the scope opened by `begin_status_bar`.

```titan signature
function end_status_bar(ui: cui.Context)
```

C: `cui_status_bar_end` (`cui.h`). Wrapper result allocations: none.

### `status_bar`

Status bar: a thin bar along the bottom of a window, with a hairline on top and no fill of its own (put it in a box with the background you want). The closure form of `begin_status_bar`/`end_status_bar`.

```titan signature
function status_bar(ui: cui.Context, id: string, body: function(), no_border: boolean)
```

- `body`: builds the scope's content
- `no_border`: Draws no border.

C: `cui_status_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `status_bar_item`

A small clickable item ("Ln 12, Col 4", "UTF-8").

```titan signature
function status_bar_item(ui: cui.Context, label: string, icon: string?, tone: cui.Tone?, tooltip: string?,
                         disabled: boolean): boolean
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `tooltip`: Text shown when the pointer rests on it.
- `disabled`: Greyed out, and takes no input.

C: `cui_status_bar_item_ex` (`cui.h`). Wrapper result allocations: none.

### `status_bar_progress`

A small progress bar with an optional label. value is 0..1.

```titan signature
function status_bar_progress(ui: cui.Context, value: float, label: string?, indeterminate: boolean, width: float?)
```

- `label`: A label shown above or beside the control.
- `indeterminate`: An animation with no amount, for work of unknown length.
- `width`: Width in points; 0 uses the component's own.

C: `cui_status_bar_progress_ex` (`cui.h`). Wrapper result allocations: none.

### `status_bar_spacer`

CUI component.

```titan signature
function status_bar_spacer(ui: cui.Context)
```

C: `cui_status_bar_spacer` (`cui.h`). Wrapper result allocations: none.

### `status_bar_text`

A message; `tone` colors its icon.

```titan signature
function status_bar_text(ui: cui.Context, text: string, icon: string?, tone: cui.Tone?, tooltip: string?,
                         disabled: boolean)
```

- `icon`: An icon: a `icons.*` constant, or a string from another icon font.
- `tone`: One of `cui.TONE_NEUTRAL`, `cui.TONE_INFO`, `cui.TONE_SUCCESS`, `cui.TONE_WARNING`, `cui.TONE_DANGER`, `cui.TONE_VIOLET`, `cui.TONE_TEAL`, `cui.TONE_ROSE` or `cui.TONE_ACCENT`.
- `tooltip`: Text shown when the pointer rests on it.
- `disabled`: Greyed out, and takes no input.

C: `cui_status_bar_text_ex` (`cui.h`). Wrapper result allocations: none.

### `stepper`

Process steps; labels collapse to fit the width of their own row.

```titan signature
function stepper(ui: cui.Context, steps: {string}, current: integer)
```

- `current`: 1-based, `0` for none

C: `cui_stepper` (`cui.h`). Wrapper result allocations: none.

### `tabs`

CUI component.

```titan signature
function tabs(ui: cui.Context, id: string, items: {string}, index: integer?, variant: cui.TabsVariant?,
              icons: {string}?, full_width: boolean): (boolean, integer)
```

- `index`: 1-based, `0` for none
- `variant`: One of `cui.TABS_UNDERLINE` or `cui.TABS_PILL`.
- `icons`: One icon per item, in the same order as the items.
- `full_width`: Stretches to the width of its container.

Returns: the updated `index` (1-based, `0` for none).

C: `cui_tabs_ex` (`cui.h`). Wrapper result allocations: none.

### `begin_title_bar`

Title bar: the top row of a window that draws its own title bar (`app.create` with `custom_title_bar = true`), with an optional icon and title, then the app's controls, and the window buttons (minimize, maximize or restore, close) at the end. Always pair it with `end_title_bar`.

```titan signature
function begin_title_bar(ui: cui.Context, id: string, icon: string?, title: string?, no_border: boolean,
                         no_window_buttons: boolean)
```

- `icon`: before the title, in the accent color
- `title`: the app's or the document's name
- `no_border`: no hairline under the bar
- `no_window_buttons`: a segment over a sidebar: the window buttons are in another one

C: `cui_title_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `end_title_bar`

Ends the scope opened by `begin_title_bar`.

```titan signature
function end_title_bar(ui: cui.Context)
```

C: `cui_title_bar_end` (`cui.h`). Wrapper result allocations: none.

### `title_bar`

Title bar: the top row of a window that draws its own title bar (`app.create` with `custom_title_bar = true`), with an optional icon and title, then the app's controls, and the window buttons (minimize, maximize or restore, close) at the end. The closure form of `begin_title_bar`/`end_title_bar`.

```titan signature
function title_bar(ui: cui.Context, id: string, body: function(), icon: string?, title: string?, no_border: boolean,
                   no_window_buttons: boolean)
```

- `body`: builds the scope's content
- `icon`: before the title, in the accent color
- `title`: the app's or the document's name
- `no_border`: no hairline under the bar
- `no_window_buttons`: a segment over a sidebar: the window buttons are in another one

C: `cui_title_bar_begin` (`cui.h`). Wrapper result allocations: none.

### `toc`

CUI component.

```titan signature
function toc(ui: cui.Context, scroll_id: string, items: {TocItem}): integer
```

Returns: the section now active (1-based).

C: `cui_toc` (`cui.h`). Wrapper result allocations: none.

### `toc_anchor`

CUI component.

```titan signature
function toc_anchor(ui: cui.Context, anchor: string)
```

C: `cui_toc_anchor` (`cui.h`). Wrapper result allocations: none.

### `begin_toolbar`

Always pair it with `end_toolbar`.

```titan signature
function begin_toolbar(ui: cui.Context, id: string, no_border: boolean, style: cui.ToolbarStyle?)
```

- `no_border`: plain style: no hairline under the strip
- `style`: One of `cui.TOOLBAR_PLAIN`, `cui.TOOLBAR_GROUPED` or `cui.TOOLBAR_FLOATING`.

C: `cui_toolbar_begin` (`cui.h`). Wrapper result allocations: none.

### `end_toolbar`

Ends the scope opened by `begin_toolbar`.

```titan signature
function end_toolbar(ui: cui.Context)
```

C: `cui_toolbar_end` (`cui.h`). Wrapper result allocations: none.

### `toolbar`

The closure form of `begin_toolbar`/`end_toolbar`.

```titan signature
function toolbar(ui: cui.Context, id: string, body: function(), no_border: boolean, style: cui.ToolbarStyle?)
```

- `body`: builds the scope's content
- `no_border`: plain style: no hairline under the strip
- `style`: One of `cui.TOOLBAR_PLAIN`, `cui.TOOLBAR_GROUPED` or `cui.TOOLBAR_FLOATING`.

C: `cui_toolbar_begin` (`cui.h`). Wrapper result allocations: none.

### `toolbar_separator`

CUI component.

```titan signature
function toolbar_separator(ui: cui.Context)
```

C: `cui_toolbar_separator` (`cui.h`). Wrapper result allocations: none.

### `toolbar_spacer`

pushes the following items to the right

```titan signature
function toolbar_spacer(ui: cui.Context)
```

C: `cui_toolbar_spacer` (`cui.h`). Wrapper result allocations: none.
