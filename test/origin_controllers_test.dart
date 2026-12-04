import 'package:flutter_test/flutter_test.dart';
import 'package:remembrew/domain/enums.dart';
import 'package:remembrew/domain/models.dart';
import 'package:remembrew/features/edit/origin_fields.dart';

void main() {
  OriginControllers controllers() {
    final f = OriginControllers();
    addTearDown(f.dispose);
    return f;
  }

  group('OriginControllers', () {
    test('load an origin and write it back unchanged', () {
      final o = Origin(
        countryCode: 'CO',
        region: 'Huila',
        producer: 'El Paraíso',
        altitudeMin: 1700,
        altitudeMax: 1900,
        varieties: 'Caturra',
        harvest: '2024/25',
        process: ProcessMethod.washed,
        percent: 60,
      );
      final f = OriginControllers.fromOrigin(o);
      addTearDown(f.dispose);
      final back = Origin(countryCode: 'CO');
      f.writeTo(back);
      expect(back.toRow(1, 0), o.toRow(1, 0));
    });

    test('empty or blank fields are saved as nothing', () {
      final f = controllers()
        ..region.text = '  '
        ..producer.text = '';
      final o = Origin(countryCode: 'CO', region: 'Old', producer: 'Old');
      f.writeTo(o);
      expect([o.region, o.producer, o.altitudeMin, o.varieties, o.harvest, o.process, o.percent],
          everyElement(isNull));
    });

    test('text is trimmed', () {
      final f = controllers()..producer.text = '  Veloso ';
      final o = Origin(countryCode: 'BR');
      f.writeTo(o);
      expect(o.producer, 'Veloso');
    });

    test('a single altitude fills both ends of the range', () {
      final from = controllers()..altMin.text = '1800';
      final to = controllers()..altMax.text = '2000';
      final a = Origin(countryCode: 'CO'), b = Origin(countryCode: 'CO');
      from.writeTo(a);
      to.writeTo(b);
      expect([a.altitudeMin, a.altitudeMax], [1800, 1800]);
      expect([b.altitudeMin, b.altitudeMax], [2000, 2000]);
    });

    test('the share is kept only between 1 and 100', () {
      final f = controllers();
      for (final (text, value) in [
        ('', null),
        ('0', null),
        ('1', 1),
        ('60', 60),
        ('100', 100),
        ('101', null),
        ('abc', null),
      ]) {
        f.percent.text = text;
        expect(f.percentValue, value, reason: text);
      }
    });

    test('a coffee without origins keeps farm, altitude, variety, harvest and process', () {
      final f = controllers()
        ..region.text = 'Ignored'
        ..producer.text = 'Coop'
        ..altMin.text = '1500'
        ..varieties.text = 'SL28'
        ..harvest.text = '2025'
        ..percent.text = '50'
        ..process.value = ProcessMethod.natural;
      final c = Coffee();
      f.writeToCoffee(c);
      expect([c.producer, c.altitudeMin, c.altitudeMax, c.varieties, c.harvest, c.process],
          ['Coop', 1500, 1500, 'SL28', '2025', ProcessMethod.natural]);

      final back = OriginControllers.fromCoffee(c);
      addTearDown(back.dispose);
      expect(back.producer.text, 'Coop');
      expect(back.process.value, ProcessMethod.natural);
      expect(back.region.text, isEmpty); // a coffee has no region of its own
    });

    test('the snapshot changes with any field, process included', () {
      final f = controllers();
      final before = f.snapshot;
      f.process.value = ProcessMethod.honey;
      expect(f.snapshot, isNot(before));
      final withProcess = f.snapshot;
      f.harvest.text = '2025';
      expect(f.snapshot, isNot(withProcess));
    });
  });

  test('countryLabel shows the flag and the name', () {
    expect(countryLabel('CO'), contains('Colombia'));
    expect(countryLabel('CO'), startsWith('🇨🇴'));
  });
}
