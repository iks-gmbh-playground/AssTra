import 'package:asstra/common/asstra.constants.dart';
import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:flutter/material.dart';
/*
  Allows input of a duration in seconds without text input:
  ++ / -- change the minutes, + / - change the seconds in steps of secondsStepToPlay
*/
class DurationInput extends StatefulWidget {
  final int initSeconds;
  final Color buttonColor;
  final int minSeconds;
  final int maxSeconds;
  /// called with the new duration whenever it is changed by a button
  final ValueChanged<int>? onChanged;

  const DurationInput( {required this.initSeconds, required this.buttonColor,
                        required this.minSeconds, required this.maxSeconds, this.onChanged, super.key});

  @override State<DurationInput> createState() => _DurationInputState();
}

class _DurationInputState extends State<DurationInput> {
  late int _seconds = widget.initSeconds;

  @override
  Widget build(BuildContext context) {

    TextStyle textStyle = const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
      color: Colors.black
    );

    ButtonStyle buttonStyle = ButtonStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      minimumSize: const WidgetStatePropertyAll(Size(40, 10)),
      shape: WidgetStatePropertyAll<RoundedRectangleBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
          )),
      backgroundColor: WidgetStatePropertyAll(widget.buttonColor)
    );

    Widget button(String label, int addSeconds) {
      return TextButton(
          onPressed: () {addToSeconds(addSeconds);},
          style: buttonStyle,
          child: Text(label, style: textStyle));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: <Widget>[
        button('++', 60),
        button('+', secondsStepToPlay),
        const SizedBox(width: 15),
        AssTraStringUtil.markdownStringToSizedText16('*${AssTraStringUtil.secondsToShortString(_seconds)}*'),
        const SizedBox(width: 15),
        button('-', -secondsStepToPlay),
        button('--', -60),
      ]
    ));
  }

  void addToSeconds(int addSeconds) {
    setState(() => _seconds = (_seconds + addSeconds).clamp(widget.minSeconds, widget.maxSeconds));
    widget.onChanged?.call(_seconds);
  }
}
