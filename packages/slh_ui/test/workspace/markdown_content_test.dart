import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_ui/src/theme/slh_theme.dart';
import 'package:slh_ui/src/workspace/markdown_content.dart';

void main() {
  test('theme uses bundled Noto fonts with CJK and Latin fallbacks', () {
    final theme = SlhTheme.light();
    final body = theme.textTheme.bodyMedium!;
    expect(body.fontFamily, 'packages/slh_ui/NotoSans');
    expect(body.fontFamilyFallback, [
      'packages/slh_ui/NotoSansSC',
      'packages/slh_ui/NotoSansTC',
      'packages/slh_ui/NotoSansJP',
      'packages/slh_ui/NotoSansKR',
    ]);
  });

  testWidgets('renders GFM tables, quotes, task lists, emphasis and nesting', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SlhTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: SlhMarkdown(
              text: '''
## 接入手册

> 引用：本地端点需要显式 opt-in。

| 模型 | 窗口 |
| --- | ---: |
| Qwen | `262144` |

- [x] 已完成
- [ ] 待办
  - 嵌套子项

**加粗**、*斜体*、~~删除~~、[链接](https://example.com) 与 `inline`。

1. 第一步
2. 第二步

---

```dart
final ok = true; // 中文注释
```
''',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Table), findsOneWidget);
    expect(find.text('模型'), findsOneWidget);
    expect(find.text('Qwen'), findsOneWidget);
    expect(find.textContaining('引用：本地端点需要显式'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('待办'), findsOneWidget);
    expect(find.text('嵌套子项'), findsOneWidget);
    expect(find.textContaining('加粗'), findsOneWidget);
    expect(find.textContaining('斜体'), findsOneWidget);
    expect(find.textContaining('删除'), findsOneWidget);
    expect(find.textContaining('链接'), findsOneWidget);
    expect(find.text('第一步'), findsOneWidget);
    expect(find.text('第二步'), findsOneWidget);
    expect(find.text('dart'), findsOneWidget);
  });
}
