class SecondaryAccount {
  int? localId;
  String accountId;
  String identifierLetter;
  String referenceKey;
  String? displayName;
  bool isActive;
  int? pairedAtMs;
  int? createdAtMs;

  SecondaryAccount({
    this.localId,
    required this.accountId,
    required this.identifierLetter,
    required this.referenceKey,
    this.displayName,
    this.isActive = true,
    this.pairedAtMs,
    this.createdAtMs,
  });

  /// API field name for counter label.
  String? get label => displayName;

  Map<String, dynamic> toMap() {
    return {
      if (localId != null) 'local_id': localId,
      'account_id': accountId,
      'identifier_letter': identifierLetter.toUpperCase(),
      'reference_key': referenceKey,
      'display_name': displayName,
      'is_active': isActive ? 1 : 0,
      'paired_at': pairedAtMs,
      'created_at': createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory SecondaryAccount.fromMap(Map<String, dynamic> map) {
    return SecondaryAccount(
      localId: map['local_id'] as int?,
      accountId: map['account_id'] as String,
      identifierLetter: (map['identifier_letter'] as String).toUpperCase(),
      referenceKey: map['reference_key'] as String,
      displayName: map['display_name'] as String?,
      isActive: (map['is_active'] as int? ?? 1) == 1,
      pairedAtMs: map['paired_at'] as int?,
      createdAtMs: map['created_at'] as int?,
    );
  }

  factory SecondaryAccount.fromApiJson(Map<String, dynamic> json) {
    return SecondaryAccount(
      accountId: json['accountId']?.toString() ?? '',
      identifierLetter:
          (json['identifierLetter']?.toString() ?? '').toUpperCase(),
      referenceKey: (json['referenceKey']?.toString() ?? '').toUpperCase(),
      displayName: json['label']?.toString() ?? json['displayName']?.toString(),
      isActive: json['isActive'] != false,
    );
  }

  SecondaryAccount copyWith({
    int? localId,
    String? accountId,
    String? identifierLetter,
    String? referenceKey,
    String? displayName,
    bool? isActive,
    int? pairedAtMs,
    int? createdAtMs,
  }) {
    return SecondaryAccount(
      localId: localId ?? this.localId,
      accountId: accountId ?? this.accountId,
      identifierLetter: identifierLetter ?? this.identifierLetter,
      referenceKey: referenceKey ?? this.referenceKey,
      displayName: displayName ?? this.displayName,
      isActive: isActive ?? this.isActive,
      pairedAtMs: pairedAtMs ?? this.pairedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  String get orderNumberExample => '${identifierLetter}_0001';
}
