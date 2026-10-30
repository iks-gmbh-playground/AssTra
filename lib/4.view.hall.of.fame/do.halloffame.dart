import 'package:hive/hive.dart';

part 'do.halloffame.g.dart';

@HiveType(typeId: 1)
class HallOfFameEntry {
  @HiveField(0)
  final int numberOfOkQuestInSequence;
  @HiveField(1)
  final String name;
  @HiveField(2)
  final String timestamp;
  @HiveField(3)
  final int millisNeeded;
  @HiveField(4)
  final String direction;

  // Total number of quests; null in entries saved before error rates were allowed (all of them were 100% correct).
  @HiveField(5)
  final int? numberOfQuests;

  HallOfFameEntry(this.numberOfOkQuestInSequence, this.name, this.timestamp, this.millisNeeded, this.direction, [this.numberOfQuests]);

  int get questsTotal => numberOfQuests ?? numberOfOkQuestInSequence;

  String get scoreText => questsTotal == numberOfOkQuestInSequence ? '$numberOfOkQuestInSequence' : '$numberOfOkQuestInSequence/$questsTotal';

  /// A new list, best entry first; [list] itself stays untouched.
  static List<HallOfFameEntry> sort(List<HallOfFameEntry> list) {
    return list.toList()..sort((a, b) => compare(b, a));
  }

  static int findIndex(List<HallOfFameEntry> hallOfFameData, int questsOk, int questsTotal, int millisNeeded) {
    var candidate = HallOfFameEntry(questsOk, '', '', millisNeeded, '', questsTotal);
    hallOfFameData = HallOfFameEntry.sort(hallOfFameData);
    int i = 0;
    for(i=0; i<hallOfFameData.length; i++) {
      if (compare(candidate, hallOfFameData.elementAt(i)) > 0) {
        return i;
      }
    }
    return i;
  }

  /// Ascending order (worse < better): 1. share of correct quests, 2. number of quests, 3. time needed (less is better).
  static int compare(HallOfFameEntry a, HallOfFameEntry b) {
    int byShare = (a.numberOfOkQuestInSequence * b.questsTotal).compareTo(b.numberOfOkQuestInSequence * a.questsTotal);
    if (byShare != 0) return byShare;
    int byQuests = a.questsTotal.compareTo(b.questsTotal);
    if (byQuests != 0) return byQuests;
    return b.millisNeeded.compareTo(a.millisNeeded);
  }
}

