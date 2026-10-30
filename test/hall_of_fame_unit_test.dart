import 'package:asstra/4.view.hall.of.fame/do.halloffame.dart';
import 'package:flutter_test/flutter_test.dart';


void main() {
  test('sort HallOfFameEntries', () {
    List<HallOfFameEntry> result = HallOfFameEntry.sort(getHallOfFameData());
    expect(result.elementAt(0).name, 'John');
    expect(result.elementAt(1).name, 'Tom');
    expect(result.elementAt(7).name, 'Lilo');
    expect(result.elementAt(8).name, 'Rob');
  });

  test('sort leaves the given list untouched', () {
    var data = getHallOfFameData();
    var before = data.map((e) => e.name).toList();
    HallOfFameEntry.sort(data);
    expect(data.map((e) => e.name).toList(), before);
  });

  test('sort puts the best entry first', () {
    var result = HallOfFameEntry.sort(getHallOfFameData());
    expect(result.first.name, 'John');
    expect(result.last.name, 'Rob');
  });

  test('a share of correct quests beats a higher number of correct ones', () {
    var list = [HallOfFameEntry(10, 'ninetyPercent', 't', 1, 'Forwards', 11), HallOfFameEntry(5, 'perfect', 't', 1, 'Forwards', 5)];
    expect(HallOfFameEntry.sort(list).map((e) => e.name), ['perfect', 'ninetyPercent']);
  });

  test('find position for new HallOfFameEntry', () {
    int result = HallOfFameEntry.findIndex(getHallOfFameData(), 10, 10, 100);
    expect(result, 2);
  });

  test('a new entry worse than all others is placed behind them', () {
    expect(HallOfFameEntry.findIndex(getHallOfFameData(), 1, 1, 100000), 9);
  });

  test('a new entry in an empty list is placed first', () {
    expect(HallOfFameEntry.findIndex([], 1, 1, 100), 0);
  });
}

List<HallOfFameEntry> getHallOfFameData() {
  List<HallOfFameEntry> toReturn = List.empty(growable: true);
  toReturn.add(HallOfFameEntry(1, 'Rob', 't1', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(3, 'Tim', 't2', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(4, 'Reik', 't3', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(2, 'Lilo', 't4', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(6, 'Lulu', 't5', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(7, 'Beth', 't6', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(18, 'John', 't7', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(9, 'Lona', 't8', 1, 'Forwards'));
  toReturn.add(HallOfFameEntry(12, 'Tom', 't9', 1, 'Forwards'));

  return toReturn;
}




