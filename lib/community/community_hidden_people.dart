import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import 'community_story_messages.dart';
import 'community_story_service.dart';

Future<void> showCommunityHiddenPeople(BuildContext context,
    {CommunityStoryService? service, VoidCallback? onRestored}) {
  final theme = FlutterFlowTheme.of(context);
  final session = AppStateNotifier.instance;
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
        maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * .85),
    backgroundColor: theme.secondaryBackground,
    shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(theme.designToken.radius.lg))),
    builder: (_) => ListenableBuilder(
      listenable: session,
      builder: (_, __) => _HiddenPeople(
        key: ValueKey(session.loggedIn ? session.user?.uid : null),
        service: service ?? CommunityStoryService.instance,
        onRestored: onRestored,
      ),
    ),
  );
}

class _HiddenPeople extends StatefulWidget {
  const _HiddenPeople({super.key, required this.service, this.onRestored});
  final CommunityStoryService service;
  final VoidCallback? onRestored;

  @override
  State<_HiddenPeople> createState() => _HiddenPeopleState();
}

class _HiddenPeopleState extends State<_HiddenPeople> {
  List<CommunityHiddenAuthor>? _entries;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await widget.service.hiddenAuthors();
      if (mounted) setState(() => _entries = entries);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _restore([CommunityHiddenAuthor? entry]) async {
    if (_busy) return;
    final selected = entry == null ? _entries!.toList() : [entry];
    if (entry == null) {
      final theme = FlutterFlowTheme.of(context);
      final l = FFLocalizations.of(context);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          backgroundColor: theme.secondaryBackground,
          title: Text(l.confirmShowAll, style: theme.titleLarge),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l.getText('bingo_story_comment_delete_cancel'))),
            TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l.showAllPosts)),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final onRestored = widget.onRestored;
      await widget.service.restoreAuthors(selected);
      onRestored?.call();
      if (mounted) {
        setState(() {
          _entries = entry == null ? [] : (_entries!.toList()..remove(entry));
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final s = tokens.spacing;
    final l = FFLocalizations.of(context);
    final entries = _entries;
    final error = _error;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(s.md, s.sm, s.md, s.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: Semantics(
                    header: true,
                    child: Text(l.hiddenPeople, style: theme.titleLarge))),
            const CloseButton(),
          ]),
          if (error != null) ...[
            Text(
                error is CommunityStoryException && error.code == 'unavailable'
                    ? l.communityOffline
                    : l.communityError,
                style: theme.bodyMedium.copyWith(color: theme.error)),
            if (entries == null)
              TextButton(
                  onPressed: () {
                    setState(() => _error = null);
                    _load();
                  },
                  child: Text(l.getText('story_retry'))),
          ],
          if (_busy || (entries == null && error == null))
            LinearProgressIndicator(color: theme.primary),
          if (entries != null && entries.isEmpty)
            Padding(
                padding: EdgeInsets.all(s.lg),
                child: Text(l.nobodyHidden, style: theme.bodyLarge)),
          if (entries != null && entries.isNotEmpty)
            Flexible(
                child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.symmetric(vertical: s.sm),
              itemCount: entries.length,
              separatorBuilder: (_, __) => SizedBox(height: s.sm),
              itemBuilder: (_, index) {
                final entry = entries[index];
                return Container(
                  decoration: tokens.home.panel,
                  padding:
                      EdgeInsetsDirectional.fromSTEB(s.md, s.sm, s.sm, s.sm),
                  child: Row(children: [
                    Expanded(child: _date(context, entry.hiddenAt?.toLocal())),
                    SizedBox(width: s.sm),
                    TextButton(
                      onPressed: _busy ? null : () => _restore(entry),
                      child: Text(l.showPosts),
                    ),
                  ]),
                );
              },
            )),
          if (entries != null && entries.length > 1)
            TextButton(
                onPressed: _busy ? null : () => _restore(),
                child: Text(l.showAllPosts)),
        ]),
      ),
    );
  }

  Widget _date(BuildContext context, DateTime? date) {
    final theme = FlutterFlowTheme.of(context);
    final l = FFLocalizations.of(context);
    if (date == null) return Text(l.hiddenDateUnknown, style: theme.bodyLarge);
    final material = MaterialLocalizations.of(context);
    // The fallback Material locale uses English month names for Creole.
    final day = l.languageCode == 'cr'
        ? '${date.day}/${date.month}/${date.year}'
        : material.formatShortDate(date);
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(date),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(day, style: theme.bodyLarge),
      Text(time,
          style: theme.bodyMedium
              .copyWith(color: theme.designToken.home.mutedText)),
    ]);
  }
}
