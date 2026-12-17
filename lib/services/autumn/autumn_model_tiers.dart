class AutumnModelTier {
  final String id;
  final String label;

  const AutumnModelTier({required this.id, required this.label});
}

const List<AutumnModelTier> autumnModelTiers = <AutumnModelTier>[
  AutumnModelTier(id: 'ranger', label: 'Ranger'),
  AutumnModelTier(id: 'scout', label: 'Scout'),
  AutumnModelTier(id: 'magpie', label: 'Magpie'),
];

AutumnModelTier autumnModelTierFor(String id) {
  for (final tier in autumnModelTiers) {
    if (tier.id == id) return tier;
  }
  return autumnModelTiers.first;
}

bool isKnownAutumnModelTier(String id) =>
    autumnModelTiers.any((tier) => tier.id == id);
