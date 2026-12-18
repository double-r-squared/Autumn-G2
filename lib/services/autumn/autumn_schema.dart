class AutumnFieldSchema {
  final String key;
  final String? type;
  final String? description;
  final bool priority;

  const AutumnFieldSchema({
    required this.key,
    this.type,
    this.description,
    this.priority = false,
  });

  factory AutumnFieldSchema.fromJson(String key, Object? raw) {
    if (raw is Map) {
      return AutumnFieldSchema(
        key: key,
        type: raw['type']?.toString(),
        description: raw['description']?.toString(),
        priority: raw['priority'] == true,
      );
    }
    return AutumnFieldSchema(key: key, type: raw?.toString());
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': type,
      'description': description,
      'priority': priority,
    };
  }
}

/// Optional per-output schema metadata from Autumn's `/task/{id}/output`
/// `output.schema` + `output.schema_order`. Rows work without it; when present
/// it drives ordering and primary-name selection without per-schema code.
class AutumnSchema {
  final Map<String, AutumnFieldSchema> fields;
  final List<String> order;

  const AutumnSchema({
    this.fields = const <String, AutumnFieldSchema>{},
    this.order = const <String>[],
  });

  bool get isEmpty => fields.isEmpty && order.isEmpty;

  factory AutumnSchema.fromJson(Object? rawSchema, [Object? rawOrder]) {
    final fields = <String, AutumnFieldSchema>{};
    if (rawSchema is Map) {
      for (final entry in rawSchema.entries) {
        fields[entry.key.toString()] = AutumnFieldSchema.fromJson(
          entry.key.toString(),
          entry.value,
        );
      }
    }
    final ordered = <String>[];
    final seen = <String>{};
    void addKey(Object? value) {
      final key = value?.toString();
      if (key == null || key.isEmpty || !fields.containsKey(key)) return;
      if (seen.add(key)) ordered.add(key);
    }

    if (rawOrder is List) {
      for (final value in rawOrder) {
        addKey(value);
      }
    }
    for (final key in fields.keys) {
      if (seen.add(key)) ordered.add(key);
    }
    return AutumnSchema(fields: fields, order: ordered);
  }

  factory AutumnSchema.fromStored(Object? raw) {
    if (raw is! Map) return const AutumnSchema();
    return AutumnSchema.fromJson(raw['fields'], raw['order']);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fields': <String, dynamic>{
        for (final entry in fields.entries)
          entry.key: entry.value.toJson(),
      },
      'order': order,
    };
  }

  List<String> orderedKeys(Iterable<String> rowKeys) {
    final keys = rowKeys.toList();
    final keySet = keys.toSet();
    final seen = <String>{};
    final out = <String>[];
    void add(String key) {
      if (keySet.contains(key) && seen.add(key)) out.add(key);
    }

    for (final key in order) {
      add(key);
    }
    for (final key in keys) {
      add(key);
    }
    return out;
  }

  String? titleKey(Iterable<String> rowKeys) {
    final keys = orderedKeys(rowKeys);
    for (final key in keys) {
      final spec = fields[key];
      if (spec?.type == 'name' && spec?.priority == true) return key;
    }
    for (final key in keys) {
      if (fields[key]?.type == 'name') return key;
    }
    return null;
  }
}
