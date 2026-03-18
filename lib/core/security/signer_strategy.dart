enum SignerStrategy {
  aoemOnly,
  aoemFirst,
  localOnly;

  String get persistedValue {
    switch (this) {
      case SignerStrategy.aoemOnly:
        return 'aoem_only';
      case SignerStrategy.aoemFirst:
        return 'aoem_first';
      case SignerStrategy.localOnly:
        return 'local_only';
    }
  }

  String get label {
    switch (this) {
      case SignerStrategy.aoemOnly:
        return 'AOEM only';
      case SignerStrategy.aoemFirst:
        return 'AOEM first';
      case SignerStrategy.localOnly:
        return 'Local only';
    }
  }

  static SignerStrategy fromPersisted(String? value) {
    switch (value) {
      case 'aoem_only':
        return SignerStrategy.aoemOnly;
      case 'local_only':
        return SignerStrategy.localOnly;
      case 'aoem_first':
      default:
        return SignerStrategy.aoemFirst;
    }
  }
}
