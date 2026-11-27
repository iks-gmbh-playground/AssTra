# AssTra

*AssTra: play, learn, know* - your association trainer. A Flutter app (released as an Android APK)
that trains associations such as *country - capital* or *element symbol - element group*.

## Features

- **Library**: pick a knowledge field or a whole knowledge area and
  - *learn* it: the answer is revealed on request and rated by yourself,
  - *train* it: answer by choosing among several offered answers; associations answered correctly often enough
    in a row count as learned (saved per direction),
  - *play* it as a **Match** (a fixed number of quests) or a **Race** (as many quests as possible in a given time).
- **Directions**: forwards (key asked), backwards (value asked) or mixed, for knowledge fields that allow both.
- **Recent errors**: associations answered wrong in a game (*Match*, *Race* or *Endless Quiz*) are remembered per
  direction and can be trained again. A correct answer in a game removes them automatically; otherwise they are
  removed by hand. Learning and training neither collect nor remove them.
- **Endless Quiz**: plays all knowledge fields mixed, with a series and a total score. A series which was not
  continued for half an hour starts again at 0.
- **Manage knowledge**: view, edit, import, export and delete knowledge fields.
- **Hall of Fame**: high scores per knowledge field and knowledge area.
- **Configuration**: number of answers per quest, waiting time before the next quest, the number of correct answers
  in a row that counts as learned, the error rate limit for high scores and more.

## Knowledge field files

A knowledge field is a text file (UTF-8) which can be imported and exported in the app:

```
Geography
Country # Capital
What is the capital of <>?
In which country is <> the capital?
Norway # Oslo
Sweden # Stockholm
```

1. The knowledge area.
2. The name of the key and the name of the value, separated by `#`.
3. The question forwards, `<>` is replaced by the key.
4. The question backwards, empty if the field is asked forwards only.
5. From line 5 on one association per line, key and value separated by `#`. Lines starting with `#` are ignored.

Some knowledge fields are installed on the first start, see `assets/defaultKnowledgeFields`.
Export and import use the system file dialogs, no storage permission is needed.

## Project structure

Every area of the app has its own folder in `lib`; `do.*` files hold data and logic, `view.*` files the widgets
and `text.*` files the texts:

| Folder | Content |
|---|---|
| `lib/1.library.train.and.play` | library, start dialog, execution of a learn / train / play session, results, recent errors |
| `lib/2.manage.knowledge.base` | knowledge fields (Hive model), import / export / view / edit |
| `lib/3.endless.quiz` | rules and view of the endless quiz |
| `lib/4.view.hall.of.fame` | high scores |
| `lib/5.change.configuration` | configuration |
| `lib/6.about` | about and FAQ |
| `lib/common` | constants, shared widgets and utilities |

The data lives in Hive boxes (`lib/do.main.dart`: `AssTraRuntimeData`) and is loaded once at startup
(`lib/do.init.dart`).

## Development

```
flutter pub get
flutter run                  # run on a connected device or emulator
flutter test                 # unit and widget tests
flutter analyze --fatal-infos
flutter build apk            # installable APK
dart run build_runner build --delete-conflicting-outputs   # after changing an annotated model class
```

Release builds are signed with the keystore described in `android/key.properties` (not part of the repository).
Without it a debug APK can be built.

### Checks

`.github/workflows/ci.yml` runs on every push to `main` and on every pull request:

1. `flutter pub get --enforce-lockfile`: `pubspec.lock` is up to date.
2. `build_runner` and `git diff --exit-code -- '*.g.dart'`: the generated Hive adapters are the ones the annotations produce.
3. `flutter analyze --fatal-infos`: no finding at all. `analysis_options.yaml` adds strict typing (`strict-casts`,
   `strict-inference`, `strict-raw-types`) and further lints to `flutter_lints`.
4. `flutter test --coverage`: the coverage report is kept as an artifact.

Run the same commands locally before pushing. Every bug fixed gets a regression test next to the existing tests
(`test/*_test.dart`), which fails without the fix.

## Data

- A knowledge field is identified by its **id**, not by its name: the name (`key - value`) is the same for fields of
  different areas and changes with them. The learned associations, the recent errors, the hall of fame and the usage
  order all refer to the id. An import replaces a knowledge field only if area and names are the same.
- Data saved by an older version is migrated when the app starts (`AssTraDbInit.migrate` in `lib/do.init.dart`,
  marked by `DataVersion` in the properties box). The migration can be repeated without loss.
- The `*.g.dart` files are generated Hive adapters, never edit them by hand: change the annotated class
  (`@HiveType` / `@HiveField`, constructor) and run `build_runner`. `KnowledgeField` takes its associations and its
  optional id through the constructor for exactly this reason; knowledge fields saved without an id get a new one.
