import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:flutter/material.dart';


/// the three shapes of the bar, by the texts it shows
enum _BarKind { mainTitle, subTitle, subTitleWithSubLine }

class AssTraAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String mainTitle;
  final String subTitle;
  final String subTitleSubLine;
  final bool withFlowControlIcon;
  final VoidCallback? backFunction;

  const AssTraAppBar({required this.mainTitle,
                      required this.subTitle,
                      required this.subTitleSubLine,
                      required this.withFlowControlIcon,
                      this.backFunction,
                      super.key});

  @override
  Widget build(BuildContext context) {
    if (_kind == _BarKind.mainTitle) {
      return AppBar(
            automaticallyImplyLeading: withFlowControlIcon ? true : false,
            backgroundColor: Theme.of(context).colorScheme.primary,
            title: Center(
                child: Text(mainTitle)
            )
        );
      }

      if (_kind == _BarKind.subTitle) {
        return AppBar(
            automaticallyImplyLeading: withFlowControlIcon ? true : false,
            backgroundColor: Theme
                .of(context)
                .colorScheme
                .secondary,
            title: Align(
              alignment: Alignment.topCenter,
              child: AssTraStringUtil.markdownStringToSizedText22('*$subTitle*')
            )
        );
      }

      return AppBar(
        leading: backFunction != null ? BackButton(onPressed: backFunction) : null,
          automaticallyImplyLeading: withFlowControlIcon ? true : false,
          toolbarHeight: 80,
          backgroundColor: Theme.of(context).colorScheme.secondary,
          title: Column(
              children: <Widget>[
                Align(
                    alignment: Alignment.topCenter,
                    child: AssTraStringUtil.markdownStringToSizedText22('*$subTitle*')
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: AssTraStringUtil.markdownStringToSizedText22(subTitleSubLine),
                ),
              ]
          )
      );
  }

  /// decided once here, so build and height cannot disagree
  _BarKind get _kind {
    if (mainTitle != '') return _BarKind.mainTitle;
    if (subTitleSubLine == '') return _BarKind.subTitle;
    return _BarKind.subTitleWithSubLine;
  }

  /// the height of the bar depends on the lines it shows
  double get height => switch (_kind) {
        _BarKind.mainTitle => 60.0,
        _BarKind.subTitle => 50.0,
        _BarKind.subTitleWithSubLine => 80.0,
      };

  @override
  Size get preferredSize => Size.fromHeight(height);
}
