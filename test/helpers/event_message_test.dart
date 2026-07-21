import 'package:test/test.dart';
import 'package:legava_flutter/helpers/event_message.dart';

void main() {
  group('EventMessage', () {
    group('default constructor', () {
      test('creates instance with all fields null', () {
        final msg = EventMessage();
        expect(msg.what, isNull);
        expect(msg.tag, isNull);
        expect(msg.obj, isNull);
      });
    });

    group('fromTag', () {
      test('sets tag, what and obj remain null', () {
        final msg = EventMessage.fromTag('sourceA');
        expect(msg.tag, 'sourceA');
        expect(msg.what, isNull);
        expect(msg.obj, isNull);
      });

      test('accepts empty string as tag', () {
        final msg = EventMessage.fromTag('');
        expect(msg.tag, '');
        expect(msg.what, isNull);
        expect(msg.obj, isNull);
      });
    });

    group('fromWhat', () {
      test('sets what, tag and obj remain null', () {
        final msg = EventMessage.fromWhat(42);
        expect(msg.what, 42);
        expect(msg.tag, isNull);
        expect(msg.obj, isNull);
      });

      test('accepts zero as what', () {
        final msg = EventMessage.fromWhat(0);
        expect(msg.what, 0);
      });

      test('accepts negative what', () {
        final msg = EventMessage.fromWhat(-1);
        expect(msg.what, -1);
      });
    });

    group('fromWhatAndObj', () {
      test('sets what and obj, tag remains null', () {
        final msg = EventMessage.fromWhatAndObj(1, 'payload');
        expect(msg.what, 1);
        expect(msg.obj, 'payload');
        expect(msg.tag, isNull);
      });

      test('obj can be null', () {
        final msg = EventMessage.fromWhatAndObj(2, null);
        expect(msg.what, 2);
        expect(msg.obj, isNull);
      });

      test('obj can be an int', () {
        final msg = EventMessage.fromWhatAndObj(3, 99);
        expect(msg.what, 3);
        expect(msg.obj, 99);
      });

      test('obj can be a List', () {
        final data = [1, 2, 3];
        final msg = EventMessage.fromWhatAndObj(4, data);
        expect(msg.what, 4);
        expect(msg.obj, data);
      });

      test('obj can be a Map', () {
        final data = {'key': 'value'};
        final msg = EventMessage.fromWhatAndObj(5, data);
        expect(msg.what, 5);
        expect(msg.obj, data);
      });
    });

    group('fromTagAndObj', () {
      test('sets tag and obj, what remains null', () {
        final msg = EventMessage.fromTagAndObj('src', 'data');
        expect(msg.tag, 'src');
        expect(msg.obj, 'data');
        expect(msg.what, isNull);
      });

      test('obj can be null', () {
        final msg = EventMessage.fromTagAndObj('src', null);
        expect(msg.tag, 'src');
        expect(msg.obj, isNull);
      });

      test('obj can be a complex object', () {
        final obj = Exception('test');
        final msg = EventMessage.fromTagAndObj('err', obj);
        expect(msg.tag, 'err');
        expect(msg.obj, isA<Exception>());
      });
    });

    group('isFrom', () {
      test('returns true when tag matches', () {
        final msg = EventMessage.fromTag('sourceA');
        expect(msg.isFrom('sourceA'), isTrue);
      });

      test('returns false when tag does not match', () {
        final msg = EventMessage.fromTag('sourceA');
        expect(msg.isFrom('sourceB'), isFalse);
      });

      test('returns false when tag is null', () {
        final msg = EventMessage();
        expect(msg.isFrom('sourceA'), isFalse);
      });

      test('returns true for empty string tag match', () {
        final msg = EventMessage.fromTag('');
        expect(msg.isFrom(''), isTrue);
      });

      test('returns false for empty string vs non-empty', () {
        final msg = EventMessage.fromTag('');
        expect(msg.isFrom('sourceA'), isFalse);
      });

      test('is case-sensitive', () {
        final msg = EventMessage.fromTag('SourceA');
        expect(msg.isFrom('sourceA'), isFalse);
        expect(msg.isFrom('SourceA'), isTrue);
      });
    });

    group('maybeFrom', () {
      test('returns true when tag is in the list', () {
        final msg = EventMessage.fromTag('sourceB');
        expect(msg.maybeFrom(['sourceA', 'sourceB', 'sourceC']), isTrue);
      });

      test('returns false when tag is not in the list', () {
        final msg = EventMessage.fromTag('sourceD');
        expect(msg.maybeFrom(['sourceA', 'sourceB', 'sourceC']), isFalse);
      });

      test('returns false when tag is null', () {
        final msg = EventMessage();
        expect(msg.maybeFrom(['sourceA', 'sourceB']), isFalse);
      });

      test('returns false for empty list', () {
        final msg = EventMessage.fromTag('sourceA');
        expect(msg.maybeFrom(<String>[]), isFalse);
      });

      test('returns true when list contains the exact tag', () {
        final msg = EventMessage.fromTag('exact');
        expect(msg.maybeFrom(['exact']), isTrue);
      });

      test('returns false for empty tag against list of non-empty tags', () {
        final msg = EventMessage.fromTag('');
        expect(msg.maybeFrom(['sourceA', 'sourceB']), isFalse);
      });

      test('returns true for empty tag when list contains empty string', () {
        final msg = EventMessage.fromTag('');
        expect(msg.maybeFrom(['', 'sourceA']), isTrue);
      });
    });

    group('toString', () {
      test('formats with all null fields', () {
        final msg = EventMessage();
        expect(msg.toString(), 'EventMessage{what: null, tag: null, obj: null}');
      });

      test('formats with what set', () {
        final msg = EventMessage.fromWhat(10);
        expect(msg.toString(), 'EventMessage{what: 10, tag: null, obj: null}');
      });

      test('formats with tag set', () {
        final msg = EventMessage.fromTag('src');
        expect(msg.toString(), 'EventMessage{what: null, tag: src, obj: null}');
      });

      test('formats with all fields set', () {
        final msg = EventMessage.fromWhatAndObj(7, 'data');
        msg.tag = 'src';
        expect(msg.toString(), 'EventMessage{what: 7, tag: src, obj: data}');
      });

      test('formats with null obj explicitly', () {
        final msg = EventMessage.fromWhatAndObj(1, null);
        expect(msg.toString(), 'EventMessage{what: 1, tag: null, obj: null}');
      });
    });
  });
}
