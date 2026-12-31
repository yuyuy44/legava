import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

void main() {
  ParagraphItem text(String id, String content) => ParagraphItem(
    id: id,
    text: content,
    chapterPosition: 0,
    positionRanges: <ParagraphPositionRange>[
      ParagraphPositionRange(0, content.length, 0),
    ],
  );

  const paragraph = '他说：“你好，世界！”然后走了。';

  test('paragraph 模式整段不按标点切，仅超上限才拆', () {
    final item = text('p', paragraph);
    final whole = ParagraphSpeechQueue.build(
      <ParagraphItem>[item],
      100,
      mode: SystemSpeechPunctuation.paragraph,
    );
    expect(whole.length, 1);
    expect(whole.single.text, paragraph);

    final short = ParagraphSpeechQueue.build(
      <ParagraphItem>[item],
      6,
      mode: SystemSpeechPunctuation.paragraph,
    );
    expect(short.map((e) => e.text).join(), paragraph);
    expect(short.every((e) => e.text.length <= 6), isTrue);
  });

  test('sentence 模式只按句末标点切，吸收闭引号并保留逗号', () {
    final item = text('p', '甲，乙。丙！丁？');
    final queue = ParagraphSpeechQueue.build(
      <ParagraphItem>[item],
      100,
      mode: SystemSpeechPunctuation.sentence,
    );
    expect(queue.map((e) => e.text), <String>['甲，乙。', '丙！', '丁？']);
  });

  test('comma 模式按逗号与句末标点切', () {
    final item = text('p', '甲，乙。丙！');
    final queue = ParagraphSpeechQueue.build(
      <ParagraphItem>[item],
      100,
      mode: SystemSpeechPunctuation.comma,
    );
    expect(queue.map((e) => e.text), <String>['甲，', '乙。', '丙！']);
  });

  test('标点模式跳过小数点与英文缩写', () {
    final item = text('p', '3.14 与 Dr. Smith 来了。');
    final queue = ParagraphSpeechQueue.build(
      <ParagraphItem>[item],
      100,
      mode: SystemSpeechPunctuation.sentence,
    );
    expect(queue.length, 1);
    expect(queue.single.text, '3.14 与 Dr. Smith 来了。');
  });

  test('fromString 回退到 auto', () {
    expect(
      SystemSpeechPunctuation.fromString('paragraph'),
      SystemSpeechPunctuation.paragraph,
    );
    expect(
      SystemSpeechPunctuation.fromString(null),
      SystemSpeechPunctuation.auto,
    );
    expect(
      SystemSpeechPunctuation.fromString('unknown'),
      SystemSpeechPunctuation.auto,
    );
  });
}
