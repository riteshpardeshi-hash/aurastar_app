final _brandGameId = RegExp(r'^bg-[0-9a-f]{24}$');

/// Whether [id] is a brand's own arcade game, `bg-<id>` (backend ADR 199).
bool isBrandGameId(String id) => _brandGameId.hasMatch(id);
