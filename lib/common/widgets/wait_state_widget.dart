import 'package:asstra/common/asstra.constants.dart';
import 'package:flutter/material.dart';

import '../../text.main.dart';
import '../utils/asstra.util.dialog.dart';

class WaitStateWidget extends StatefulWidget {
  final Future<dynamic> future;
  final Widget targetWidget;
  late String waitStateText;
  late String errorText;
  late Image waitStateImage;
  late ValueChanged<dynamic> callBackFunction;
  /// offered in the error state: a way out if the error is caused by the saved data, completes when it is deleted
  final Future<void> Function()? onResetData;

  WaitStateWidget({required this.future, required this.targetWidget,
                   String? aWaitStateText, String? anErrorText, Image? aWaitStateImage,
                   ValueChanged<dynamic>? aCallBackFunction, this.onResetData,
                   super.key}) {
    waitStateText = aWaitStateText ?? textDefaultWaitStateText;
    errorText = anErrorText ?? textDefaultErrorText;
    waitStateImage = aWaitStateImage ?? noImage;
    callBackFunction = aCallBackFunction ?? (value) {};
  }

  @override State<WaitStateWidget> createState() => _WaitStateState();

  static Scaffold createWaitStateScaffold(Image image, String message, Color aTextColor, {Widget? action}) {
    var style = TextStyle(color: aTextColor, fontWeight: FontWeight.bold, fontSize: 30);
    List<Widget> children = [
      Visibility(visible: image != noImage, child: image),
      Container(alignment: Alignment.center, child: Text(message, style: style, textAlign: TextAlign.center)),
      if (action != null) Padding(padding: const EdgeInsets.only(top: 30), child: action),
    ];

    return Scaffold(body:Container(
      color: Colors.black,
      child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: children
      ),
    ));
  }
}

class _WaitStateState extends State<WaitStateWidget> {

  Future<void> confirmAndReset(BuildContext context, Future<void> Function() onResetData) async {
    bool ok = await AssTraDialogUtil.showDecisionBox(context, appStartResetTitle, appStartResetQuestion);
    if (ok) await onResetData();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
        future: widget.future, // a previously-obtained Future<String> or null
        builder: (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
          if (snapshot.hasData) {
            widget.callBackFunction.call(snapshot.data);
            return widget.targetWidget;
          }
          if (snapshot.hasError) {
            Image image = widget.waitStateImage;
            if (MediaQuery.of(context).size.height < 500) {
              image = noImage;
            }
            var onResetData = widget.onResetData;
            return WaitStateWidget.createWaitStateScaffold(image, widget.errorText, Colors.red,
                action: onResetData == null ? null : ElevatedButton(
                    onPressed: () => confirmAndReset(context, onResetData),
                    style: cancelButtonStyle,
                    child: const Text(appStartResetButtonText)));
          }
          return WaitStateWidget.createWaitStateScaffold(widget.waitStateImage, widget.waitStateText, Colors.green);
        });
  }

}
