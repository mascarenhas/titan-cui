// titan-cui browser presenter: writing the system clipboard (module `cui.clipboard`).
//
// Copy and cut in CUI text fields hand their text to the presenter. With this
// module composed and the host's `navigator.clipboard` passed as the
// `clipboard` root, the presenter forwards it with `writeText`; otherwise the
// copied text stays inside the app. Paste never needs a grant: the browser
// inserts it into the textarea, which reports it with an `input` event.

/**
 * The host's Clipboard (`navigator.clipboard`).
 * @titan-root roots.clipboard
 */
declare const clipboard: Clipboard;

declare interface Clipboard {
  writeText(data: string): Promise<void>;
}
