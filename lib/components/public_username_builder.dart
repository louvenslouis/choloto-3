import 'package:flutter/widgets.dart';

import '/services/public_username.dart';

class PublicUsernameBuilder extends StatefulWidget {
  const PublicUsernameBuilder(
      {super.key, required this.author, required this.builder});

  final PublicUsername? author;
  final Widget Function(String? name) builder;

  @override
  State<PublicUsernameBuilder> createState() => _PublicUsernameBuilderState();
}

class _PublicUsernameBuilderState extends State<PublicUsernameBuilder> {
  late Stream<String?>? _names = widget.author?.watch();

  @override
  void didUpdateWidget(PublicUsernameBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.author != widget.author) _names = widget.author?.watch();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
        stream: _names,
        // StreamBuilder retains old data during a transition. Never attribute
        // a new post to the previous author, even for one frame.
        builder: (_, snapshot) => widget.builder(
          snapshot.connectionState == ConnectionState.active
              ? snapshot.data
              : null,
        ),
      );
}
