/// Links that leave for another app.
library;

/// Whether following [href] hands the person to another app: it has a scheme, and the scheme is none of
/// `http`, `https`, `blob`, `data`, `about` and `javascript`. False for null, empty, in-page and
/// relative links.
bool handsOffHref(String? href) => throw UnimplementedError();
