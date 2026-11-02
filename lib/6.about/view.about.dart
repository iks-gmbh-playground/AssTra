
import 'package:asstra/6.about/text.about.dart';
import 'package:asstra/common/widgets/asstra_app_bar.dart';
import 'package:flutter/material.dart';

import '../common/asstra.constants.dart';
import '../common/utils/asstra.util.string.dart';

enum FaqDisplayType {first, middle, last}

class AssTraAboutView extends StatefulWidget {
  final TextStyle faqStyle = const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.blue);

  int faqNumber;
  BuildContext? context;

  AssTraAboutView({required this.faqNumber, super.key});

  @override
  State<AssTraAboutView> createState() => _AssTraAboutViewState();
}

class _AssTraAboutViewState extends State<AssTraAboutView> {
  _AssTraAboutViewState();

  final ScrollController scrollController = ScrollController();

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String lineSeparator = '----------------';
    widget.context = context;

    List<Widget> content;
    if (widget.faqNumber == 1) {
      content = createFAQContent(textAboutFaq1Title, textAboutFaq1Text, FaqDisplayType.first);
    } else if (widget.faqNumber == 2) {
        content = createFAQContent(textAboutFaq2Title, textAboutFaq2Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 3) {
      content = createFAQContent(textAboutFaq3Title, textAboutFaq3Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 4) {
      content = createFAQContent(textAboutFaq4Title, textAboutFaq4Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 5) {
      content = createFAQContent(textAboutFaq5Title, textAboutFaq5Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 6) {
      content = createFAQContent(textAboutFaq6Title, textAboutFaq6Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 7) {
      content = createFAQContent(textAboutFaq7Title, textAboutFaq7Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 8) {
      content = createFAQContent(textAboutFaq8Title, textAboutFaq8Text, FaqDisplayType.middle);
    } else if (widget.faqNumber == 9) {
      content = createFAQContent(textAboutFaq9Title, textAboutFaq9Text, FaqDisplayType.last);
    } else {
      content = [
        assTraLogo,
        AssTraStringUtil.markdownStringToSizedText16(textAboutPreText),
        const SizedBox(height: 30),
        AssTraStringUtil.markdownStringToSizedText22(textAboutTitle),
        AssTraStringUtil.markdownStringToSizedText22(textAboutVersion),
        const SizedBox(height: 15),
        AssTraStringUtil.markdownStringToSizedText18(textAboutDescription),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(1), child: Text(textAboutFaq1Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(2), child: Text(textAboutFaq2Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(3), child: Text(textAboutFaq3Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(4), child: Text(textAboutFaq4Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(5), child: Text(textAboutFaq5Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(6), child: Text(textAboutFaq6Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(7), child: Text(textAboutFaq7Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(8), child: Text(textAboutFaq8Title, style: widget.faqStyle))),
        AssTraStringUtil.markdownStringToSizedText16(lineSeparator),
        Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => goTo(9), child: Text(textAboutFaq9Title, style: widget.faqStyle))),
        const SizedBox(height: 50),
        AssTraStringUtil.markdownStringToSizedText18(textPoweredBy),
        iksLogo
      ];
    }

    if (widget.faqNumber == -1) {
      WidgetsBinding.instance
          .addPostFrameCallback((_){
        scrollController.animateTo(scrollController.position.maxScrollExtent-120,
            duration: const Duration(milliseconds: 100),
            curve: Curves.ease);
      });
    } else if (widget.faqNumber > 0) {
      WidgetsBinding.instance
          .addPostFrameCallback((_){
        if (scrollController.hasClients) {
          scrollController.jumpTo(0);
        }
      });
    }

    return Scaffold(
      appBar:  const AssTraAppBar(mainTitle: '', subTitle: textAboutTitle, subTitleSubLine: '', withFlowControlIcon: true),
      body: SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.all(10),
        child: Container(
            alignment: Alignment.topLeft,
            child: Column(children: content)
        )
      )
    );
  }

  List<Widget> createFAQContent(String title, String text, FaqDisplayType type) {
    return [
      Align(alignment: Alignment.topLeft, child: AssTraStringUtil.markdownStringToSizedText22("*$title*")),
      const SizedBox(height: 15),
      Align(alignment: Alignment.topLeft, child: AssTraStringUtil.markdownStringToSizedText22(text)),
      const SizedBox(height: 15),
      Row(children: [
        ElevatedButton(onPressed: type != FaqDisplayType.first ? () => goTo(widget.faqNumber-1) : null,
                       style: okButtonStyle,
                       child: const Text(textAboutPreviousButton)
        ),
        const Spacer(),
        ElevatedButton(onPressed: () => goTo(-1),
            style: okButtonStyle,
            child: const Text(textAboutBackButton)
         ),
        const Spacer(),
        ElevatedButton(onPressed: type != FaqDisplayType.last ? () => goTo(widget.faqNumber+1) : null,
                style: okButtonStyle,
                child: const Text(textAboutNextButton)
        )
      ])
    ];
  }

  void goTo(int faqNumber) {
    widget.faqNumber = faqNumber;
    setState(() {});
  }


}

