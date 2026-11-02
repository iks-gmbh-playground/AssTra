import 'dart:math';

import 'package:asstra/common/utils/asstra.util.string.dart';
import 'package:flutter/material.dart';
/*
  Allows input of integer numbers without text input
*/
class IntegerInput extends StatefulWidget {
  final int initValue;
  final int magnitude;
  final Color buttonColor;
  final int maxValue;
  final int minValue;
  /// called with the new value whenever it is changed by a button
  final ValueChanged<int>? onChanged;
  /// the exponent of the largest step, derived from [maxValue]
  final int scaleMaxValue;

  IntegerInput( {required this.magnitude, required this.initValue,
                 required this.buttonColor, required this.minValue, required this.maxValue,
                 this.onChanged, super.key})
      : scaleMaxValue = maxValue.toString().startsWith("1") ? maxValue.toString().length - 2 : maxValue.toString().length - 1 {
    if (magnitude > 3) throw Exception("Magnitude values larger than 3 not supported");
    if (magnitude < 1) throw Exception("Magnitude values lower than 1 not supported");
  }

  @override State<IntegerInput> createState() => _IntegerInputState();
}

class _IntegerInputState extends State<IntegerInput> {
  late int _value = widget.initValue;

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

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: <Widget>[
        Visibility(
          visible: widget.magnitude == 3,
            child: TextButton(
              onPressed: () {addToValue(getDimensionButton3());},
              style: buttonStyle,
              child: Text('+++', style: textStyle)
            )
          ),
        Visibility(
          visible: widget.magnitude >= 2,
          child: TextButton(
              onPressed: () {addToValue(getDimensionButton2());},
              style: buttonStyle,
              child: Text('++', style: textStyle)
          )
        ),
          TextButton(
                  onPressed: () {addToValue(getDimensionButton1());},
                  style: buttonStyle,
                  child: Text('+', style: textStyle)),
          const SizedBox(width: 15),
          AssTraStringUtil.markdownStringToSizedText16('*$_value*'),
          const SizedBox(width: 15),
          TextButton(
              onPressed: () {addToValue(-1 * getDimensionButton1());},
                  style: buttonStyle,
                  child: Text('-', style: textStyle)),
        Visibility(
          visible: widget.magnitude >= 2,
          child: TextButton(
              onPressed: () {addToValue(-1 * getDimensionButton2());},
              style: buttonStyle,
              child: Text('--', style: textStyle)
          )
        ),
          Visibility(
            visible: widget.magnitude == 3,
            child: TextButton(
              onPressed: () {addToValue(-1 * getDimensionButton3());},
              style: buttonStyle,
              child: Text('---', style: textStyle)),
          )
        ]
      ));
  }

  void addToValue(int addValue) {
    int newValue = _value + addValue;
    if (newValue < widget.minValue) {
      newValue = widget.minValue;
    } else if (widget.minValue <= widget.maxValue &&newValue > widget.maxValue) {
      newValue = widget.maxValue;
    }
    setState(() => _value = newValue);
    widget.onChanged?.call(newValue);
  }

  int getDimensionButton1() {
    if (widget.magnitude == 1) {
      return pow(10, widget.scaleMaxValue).toInt();
    }
    if (widget.magnitude == 2) {
      return pow(10, widget.scaleMaxValue-1).toInt();
    }
    return pow(10, widget.scaleMaxValue-2).toInt();
  }

  int getDimensionButton2() {
    if (widget.magnitude == 2) {
      return pow(10, widget.scaleMaxValue).toInt();
    }
    return pow(10, widget.scaleMaxValue-1).toInt();
  }

  int getDimensionButton3() {
    return pow(10, widget.scaleMaxValue).toInt();
  }

}
