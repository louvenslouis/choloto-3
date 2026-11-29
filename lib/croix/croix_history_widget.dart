import 'package:flutter/material.dart';

import '/components/cross_widget.dart';
import '/components/page_header_app_bar.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'croix_history_service.dart';
import 'package:go_router/go_router.dart';
import 'croix_widget.dart';

class CroixHistoryWidget extends StatefulWidget {
  const CroixHistoryWidget({
    super.key,
    this.watchMember = watchCroixHistoryMember,
    this.loadPage = loadCroixHistory,
  });

  static const routeName = 'croixHistory';
  static const routePath = '/croix/historique';

  final Stream<String?> Function() watchMember;
  final Future<CroixHistoryPage> Function(String, CroixHistoryCursor?) loadPage;

  @override
  State<CroixHistoryWidget> createState() => _CroixHistoryWidgetState();
}

class _CroixHistoryWidgetState extends State<CroixHistoryWidget> {
  late Stream<String?> _member = widget.watchMember();
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final strings = FFLocalizations.of(context);
    return Scaffold(
      backgroundColor: theme.designToken.background.home,
      appBar: PageHeaderAppBar(
        vip: true,
        leading: BackButton(onPressed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          } else {
            context.goNamed(CroixWidget.routeName);
          }
        }),
        title: Text(strings.getText('viphstttl'),
            style: theme.designToken.vip.typography.heading(22)),
      ),
      body: SafeArea(
        child: StreamBuilder<String?>(
          key: ValueKey(_attempt),
          stream: _member,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _HistoryStatus(
                  message: 'viphsterr',
                  retry: () => setState(() {
                        _attempt++;
                        _member = widget.watchMember();
                      }));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final uid = snapshot.data;
            if (uid == null) return const _HistoryStatus(message: 'viphstacc');
            return _HistoryList(
                key: ValueKey(uid), uid: uid, load: widget.loadPage);
          },
        ),
      ),
    );
  }
}

class _HistoryList extends StatefulWidget {
  const _HistoryList({super.key, required this.uid, required this.load});

  final String uid;
  final Future<CroixHistoryPage> Function(String, CroixHistoryCursor?) load;

  @override
  State<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<_HistoryList> {
  final _entries = <CroixHistoryEntry>[];
  CroixHistoryCursor? _cursor;
  bool _loading = false;
  bool _failed = false;
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await widget.load(widget.uid, _cursor);
      if (!mounted) return;
      final ids = _entries.map((entry) => entry.id).toSet();
      _entries.addAll(page.entries.where((entry) => ids.add(entry.id)));
      _cursor = page.cursor;
    } on CroixHistoryAccessDenied {
      if (!mounted) return;
      _entries.clear();
      _denied = true;
    } catch (_) {
      if (!mounted) return;
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final spacing = theme.designToken.spacing;
    if (_denied) return const _HistoryStatus(message: 'viphstacc');
    Widget footer() {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_failed) return _HistoryStatus(message: 'viphsterr', retry: _next);
      if (_cursor == null) return const SizedBox.shrink();
      return Center(
          child: TextButton(
        style: TextButton.styleFrom(textStyle: theme.labelLarge),
        onPressed: _next,
        child: Text(FFLocalizations.of(context).getText('croix_history_more')),
      ));
    }

    if (_entries.isEmpty) {
      return _loading || _failed
          ? Center(child: footer())
          : const _HistoryStatus(message: 'croix_history_empty');
    }
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 500 + spacing.md * 2),
        child: ListView.separated(
          padding: EdgeInsets.all(spacing.md),
          itemCount: _entries.length +
              (_loading || _failed || _cursor != null ? 1 : 0),
          separatorBuilder: (_, __) => SizedBox(height: spacing.md),
          itemBuilder: (context, index) {
            if (index == _entries.length) return footer();
            final entry = _entries[index];
            return CrossWidget(
                key: ValueKey(entry.id),
                date: entry.date,
                period: entry.period,
                numbers: entry.numbers);
          },
        ),
      ),
    );
  }
}

class _HistoryStatus extends StatelessWidget {
  const _HistoryStatus({required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final strings = FFLocalizations.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(theme.designToken.spacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.getText(message),
                textAlign: TextAlign.center, style: theme.bodyLarge),
            if (retry != null)
              TextButton(
                  style: TextButton.styleFrom(textStyle: theme.labelLarge),
                  onPressed: retry,
                  child: Text(strings.getText('viphstrty'))),
          ],
        ),
      ),
    );
  }
}
