// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'repository_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书籍仓储

@ProviderFor(bookRepository)
final bookRepositoryProvider = BookRepositoryProvider._();

/// 书籍仓储

final class BookRepositoryProvider
    extends $FunctionalProvider<BookRepository, BookRepository, BookRepository>
    with $Provider<BookRepository> {
  /// 书籍仓储
  BookRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookRepositoryHash();

  @$internal
  @override
  $ProviderElement<BookRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BookRepository create(Ref ref) {
    return bookRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookRepository>(value),
    );
  }
}

String _$bookRepositoryHash() => r'132abdc4cd66b9de7ecd2d0442af279ccc530ab1';

/// 书源仓储

@ProviderFor(bookSourceRepository)
final bookSourceRepositoryProvider = BookSourceRepositoryProvider._();

/// 书源仓储

final class BookSourceRepositoryProvider
    extends
        $FunctionalProvider<
          BookSourceRepository,
          BookSourceRepository,
          BookSourceRepository
        >
    with $Provider<BookSourceRepository> {
  /// 书源仓储
  BookSourceRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSourceRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSourceRepositoryHash();

  @$internal
  @override
  $ProviderElement<BookSourceRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BookSourceRepository create(Ref ref) {
    return bookSourceRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceRepository>(value),
    );
  }
}

String _$bookSourceRepositoryHash() =>
    r'15e4df35d0842e8d19930118099959bcbc20a094';

/// 替换规则仓储

@ProviderFor(replaceRuleRepository)
final replaceRuleRepositoryProvider = ReplaceRuleRepositoryProvider._();

/// 替换规则仓储

final class ReplaceRuleRepositoryProvider
    extends
        $FunctionalProvider<
          ReplaceRuleRepository,
          ReplaceRuleRepository,
          ReplaceRuleRepository
        >
    with $Provider<ReplaceRuleRepository> {
  /// 替换规则仓储
  ReplaceRuleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'replaceRuleRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$replaceRuleRepositoryHash();

  @$internal
  @override
  $ProviderElement<ReplaceRuleRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReplaceRuleRepository create(Ref ref) {
    return replaceRuleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReplaceRuleRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReplaceRuleRepository>(value),
    );
  }
}

String _$replaceRuleRepositoryHash() =>
    r'7d5340bf3a490f0973b6d4e5e4bab15760026fc3';

/// RSS 书源仓储

@ProviderFor(rssSourceRepository)
final rssSourceRepositoryProvider = RssSourceRepositoryProvider._();

/// RSS 书源仓储

final class RssSourceRepositoryProvider
    extends
        $FunctionalProvider<
          RssSourceRepository,
          RssSourceRepository,
          RssSourceRepository
        >
    with $Provider<RssSourceRepository> {
  /// RSS 书源仓储
  RssSourceRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssSourceRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssSourceRepositoryHash();

  @$internal
  @override
  $ProviderElement<RssSourceRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RssSourceRepository create(Ref ref) {
    return rssSourceRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSourceRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSourceRepository>(value),
    );
  }
}

String _$rssSourceRepositoryHash() =>
    r'8678be8266679903b61540341c75eada2605c076';

/// 书籍分组仓储

@ProviderFor(bookGroupRepository)
final bookGroupRepositoryProvider = BookGroupRepositoryProvider._();

/// 书籍分组仓储

final class BookGroupRepositoryProvider
    extends
        $FunctionalProvider<
          BookGroupRepository,
          BookGroupRepository,
          BookGroupRepository
        >
    with $Provider<BookGroupRepository> {
  /// 书籍分组仓储
  BookGroupRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookGroupRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookGroupRepositoryHash();

  @$internal
  @override
  $ProviderElement<BookGroupRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BookGroupRepository create(Ref ref) {
    return bookGroupRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookGroupRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookGroupRepository>(value),
    );
  }
}

String _$bookGroupRepositoryHash() =>
    r'03b8783bbc4d11eb52d1495b719e84118f687d95';

/// HTTP TTS 仓储

@ProviderFor(httpTtsRepository)
final httpTtsRepositoryProvider = HttpTtsRepositoryProvider._();

/// HTTP TTS 仓储

final class HttpTtsRepositoryProvider
    extends
        $FunctionalProvider<
          HttpTtsRepository,
          HttpTtsRepository,
          HttpTtsRepository
        >
    with $Provider<HttpTtsRepository> {
  /// HTTP TTS 仓储
  HttpTtsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'httpTtsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$httpTtsRepositoryHash();

  @$internal
  @override
  $ProviderElement<HttpTtsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HttpTtsRepository create(Ref ref) {
    return httpTtsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HttpTtsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HttpTtsRepository>(value),
    );
  }
}

String _$httpTtsRepositoryHash() => r'607c5366c50967ee8e609fedbe1c2a78cd19885d';

/// TXT 目录规则仓储

@ProviderFor(txtTocRuleRepository)
final txtTocRuleRepositoryProvider = TxtTocRuleRepositoryProvider._();

/// TXT 目录规则仓储

final class TxtTocRuleRepositoryProvider
    extends
        $FunctionalProvider<
          TxtTocRuleRepository,
          TxtTocRuleRepository,
          TxtTocRuleRepository
        >
    with $Provider<TxtTocRuleRepository> {
  /// TXT 目录规则仓储
  TxtTocRuleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'txtTocRuleRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$txtTocRuleRepositoryHash();

  @$internal
  @override
  $ProviderElement<TxtTocRuleRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  TxtTocRuleRepository create(Ref ref) {
    return txtTocRuleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TxtTocRuleRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TxtTocRuleRepository>(value),
    );
  }
}

String _$txtTocRuleRepositoryHash() =>
    r'4ed825a77fc5294334645b03fc3e48ca9c2ed3fb';

/// 词典规则仓储

@ProviderFor(dictRuleRepository)
final dictRuleRepositoryProvider = DictRuleRepositoryProvider._();

/// 词典规则仓储

final class DictRuleRepositoryProvider
    extends
        $FunctionalProvider<
          DictRuleRepository,
          DictRuleRepository,
          DictRuleRepository
        >
    with $Provider<DictRuleRepository> {
  /// 词典规则仓储
  DictRuleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dictRuleRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dictRuleRepositoryHash();

  @$internal
  @override
  $ProviderElement<DictRuleRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DictRuleRepository create(Ref ref) {
    return dictRuleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictRuleRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DictRuleRepository>(value),
    );
  }
}

String _$dictRuleRepositoryHash() =>
    r'c1df6c6a7e10dbbd29bf4620ca3f6bc0669855fe';

/// 键盘辅助仓储

@ProviderFor(keyboardAssistsRepository)
final keyboardAssistsRepositoryProvider = KeyboardAssistsRepositoryProvider._();

/// 键盘辅助仓储

final class KeyboardAssistsRepositoryProvider
    extends
        $FunctionalProvider<
          KeyboardAssistsRepository,
          KeyboardAssistsRepository,
          KeyboardAssistsRepository
        >
    with $Provider<KeyboardAssistsRepository> {
  /// 键盘辅助仓储
  KeyboardAssistsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'keyboardAssistsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$keyboardAssistsRepositoryHash();

  @$internal
  @override
  $ProviderElement<KeyboardAssistsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  KeyboardAssistsRepository create(Ref ref) {
    return keyboardAssistsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(KeyboardAssistsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<KeyboardAssistsRepository>(value),
    );
  }
}

String _$keyboardAssistsRepositoryHash() =>
    r'5b7b43f215b281b26e60b48db81967b486ee8ccd';

/// RSS 收藏仓储

@ProviderFor(rssStarRepository)
final rssStarRepositoryProvider = RssStarRepositoryProvider._();

/// RSS 收藏仓储

final class RssStarRepositoryProvider
    extends
        $FunctionalProvider<
          RssStarRepository,
          RssStarRepository,
          RssStarRepository
        >
    with $Provider<RssStarRepository> {
  /// RSS 收藏仓储
  RssStarRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssStarRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssStarRepositoryHash();

  @$internal
  @override
  $ProviderElement<RssStarRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RssStarRepository create(Ref ref) {
    return rssStarRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssStarRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssStarRepository>(value),
    );
  }
}

String _$rssStarRepositoryHash() => r'61d77b9f3f3d0bb95f73285fccff0547cc0b7004';

/// 搜索结果仓储

@ProviderFor(searchBookRepository)
final searchBookRepositoryProvider = SearchBookRepositoryProvider._();

/// 搜索结果仓储

final class SearchBookRepositoryProvider
    extends
        $FunctionalProvider<
          SearchBookRepository,
          SearchBookRepository,
          SearchBookRepository
        >
    with $Provider<SearchBookRepository> {
  /// 搜索结果仓储
  SearchBookRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchBookRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchBookRepositoryHash();

  @$internal
  @override
  $ProviderElement<SearchBookRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SearchBookRepository create(Ref ref) {
    return searchBookRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchBookRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchBookRepository>(value),
    );
  }
}

String _$searchBookRepositoryHash() =>
    r'58f77be812d164c6765c2cac2c2f9b20fc111813';

/// RSS 文章仓储

@ProviderFor(rssArticleRepository)
final rssArticleRepositoryProvider = RssArticleRepositoryProvider._();

/// RSS 文章仓储

final class RssArticleRepositoryProvider
    extends
        $FunctionalProvider<
          RssArticleRepository,
          RssArticleRepository,
          RssArticleRepository
        >
    with $Provider<RssArticleRepository> {
  /// RSS 文章仓储
  RssArticleRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssArticleRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssArticleRepositoryHash();

  @$internal
  @override
  $ProviderElement<RssArticleRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RssArticleRepository create(Ref ref) {
    return rssArticleRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssArticleRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssArticleRepository>(value),
    );
  }
}

String _$rssArticleRepositoryHash() =>
    r'7c91ebc74de9b523d31013d5818ff8f6532e497b';
