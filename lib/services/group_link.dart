/// A parsed group invite: `…/j/<slug>#<key>` (member) or `…/o/<slug>#<key>`
/// (owner).
class GroupLink {
  /// Scheme, authority and any path prefix before `/j/` or `/o/`; no trailing
  /// slash.
  final Uri base;
  final String slug;
  final String key;
  final bool isOwner;

  const GroupLink({
    required this.base,
    required this.slug,
    required this.key,
    required this.isOwner,
  });

  /// The link as text: `<base>/j/<slug>#<key>` or `<base>/o/<slug>#<key>`.
  String get url => '$base/${isOwner ? 'o' : 'j'}/$slug#$key';

  static GroupLink? parse(String text) {
    final Uri? uri = Uri.tryParse(text.trim());
    if (uri == null || !uri.hasAuthority) return null;
    if (uri.scheme != 'https') return null;
    if (uri.fragment.isEmpty) return null;
    final List<String> segs =
        uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.length < 2) return null;
    final String kind = segs[segs.length - 2];
    final String slug = segs.last;
    if ((kind != 'j' && kind != 'o') || slug.isEmpty) return null;
    final String prefix =
        segs.sublist(0, segs.length - 2).map(Uri.encodeComponent).join('/');
    final Uri base = Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: prefix.isEmpty ? '' : '/$prefix',
    );
    return GroupLink(
      base: base,
      slug: slug,
      key: uri.fragment,
      isOwner: kind == 'o',
    );
  }
}
