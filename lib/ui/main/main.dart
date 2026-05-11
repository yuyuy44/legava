/// Main 模块导出文件
library;

// 核心文件
export 'main_view_model.dart';
export 'main_activity.dart';
export 'main_fragment_interface.dart';

// Bookshelf 子模块
export 'bookshelf/bookshelf_view_model.dart';
export 'bookshelf/bookshelf_page.dart';
export 'bookshelf/base_bookshelf_fragment.dart';

// Bookshelf Style1 子模块
export 'bookshelf/style1/bookshelf_fragment1.dart';
export 'bookshelf/style1/books/books_fragment.dart';
export 'bookshelf/style1/books/base_books_adapter.dart';
export 'bookshelf/style1/books/books_adapter_grid.dart';
export 'bookshelf/style1/books/books_adapter_list.dart';

// Bookshelf Style2 子模块
export 'bookshelf/style2/bookshelf_fragment2.dart';
// 注意：style2 的适配器通过继承复用 style1，避免重复导出

// Explore 子模块
export 'explore/explore_view_model.dart';
export 'explore/explore_page.dart';
export 'explore/explore_adapter.dart';
export 'explore/explore_diff_item_callback.dart';

// RSS 子模块
export 'rss/rss_view_model.dart';
export 'rss/rss_page.dart';
export 'rss/rss_adapter.dart';

// My 子模块
export 'my/my_page.dart';
