/// Chat models often answer in Markdown, but the app shows plain [Text].
/// Removes bold/italic markers, heading hashes and code ticks so users never
/// see raw `**` or `##`; '- ' bullets and line breaks are kept.
String plainAiText(String text) {
  var s = text.replaceAll('\r\n', '\n');
  s = s.replaceAll(RegExp(r'```[a-zA-Z]*\n?'), '');
  s = s.replaceAll('`', '');
  s = s.replaceAll('**', '').replaceAll('__', '');
  s = s.replaceAllMapped(
    RegExp(r'^[ \t]*#{1,6}[ \t]+', multiLine: true),
    (_) => '',
  );
  s = s.replaceAllMapped(
    RegExp(r'^([ \t]*)[*+][ \t]+', multiLine: true),
    (m) => '${m[1]}- ',
  );
  s = s.replaceAllMapped(
    RegExp(r'(^|[\s(])\*(\S[^*\n]*?)\*(?=[\s).,!?:;]|$)', multiLine: true),
    (m) => '${m[1]}${m[2]}',
  );
  s = s.replaceAll(RegExp(r'^[ \t]*(-{3,}|\*{3,})[ \t]*$', multiLine: true), '');
  s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return s.trim();
}

/// Prompt rule paired with [plainAiText].
const plainTextRule =
    'Write plain text only: no Markdown (no **bold**, # headings, tables or code blocks). Use "- " for bullet points.';
