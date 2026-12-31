import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

enum CommunityVisibility { pending, enabled, disabled }

// One lazy listener for the home rail, shared links and publishing sheet.
// A cached "on" must not briefly reveal a feed disabled on another device.
Stream<CommunityVisibility> watchCommunityVisibility() =>
    FirebaseFirestore.instance
        .doc('communitySettings/config')
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map((snapshot) => communityVisibilityOf(snapshot.data()))
        .distinct();

CommunityVisibility communityVisibilityOf(Map<String, dynamic>? data) =>
    data == null || data['enabled'] == true
        ? CommunityVisibility.enabled
        : CommunityVisibility.disabled;

/// Prevent the reader from mounting (and loading posts) before a shared
/// link's visibility is known. Also dismiss an already open reader or editor.
class CommunityVisibilityGate extends StatelessWidget {
  const CommunityVisibilityGate({
    super.key,
    required this.onDisabled,
    required this.child,
  });

  final VoidCallback onDisabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final visibility = context.watch<CommunityVisibility?>();
    if (visibility == CommunityVisibility.pending) {
      return Scaffold(
        appBar: AppBar(leading: CloseButton(onPressed: onDisabled)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (visibility == CommunityVisibility.disabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            context.read<CommunityVisibility?>() ==
                CommunityVisibility.disabled &&
            ModalRoute.of(context)?.isActive == true) {
          onDisabled();
        }
      });
      return const SizedBox.shrink();
    }
    return child;
  }
}
