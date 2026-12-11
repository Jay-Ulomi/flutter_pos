import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/token_manager.dart';
import '../../../di/injection.dart';
import '../../blocs/sync/sync_bloc.dart';
import '../../blocs/sync/sync_event.dart';
import '../../blocs/sync/sync_state.dart';
import '../../widgets/aduinola/app_page.dart';

class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  State<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends State<SyncStatusScreen> {
  String? _branchId;

  @override
  void initState() {
    super.initState();
    context.read<SyncBloc>().add(const SyncStatusRequested());
    sl<TokenManager>().getBranchId().then((v) {
      if (mounted) setState(() => _branchId = v);
    });
  }

  Future<void> _confirmFullSync(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Full sync?'),
        content: const Text(
          'This replaces all local cached products, categories, and '
          'customers with a fresh copy from the server. Pending queued '
          'actions (sales/laundry) are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Full sync'),
          ),
        ],
      ),
    );
    if (confirmed == true && _branchId != null && mounted) {
      if (!context.mounted) return;
      context.read<SyncBloc>().add(SyncBootstrapRequested(_branchId!));
    }
  }

  Future<void> _confirmClearFailed(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard refused sales?'),
        content: const Text(
          'These sales never reached the server and never will, so discarding '
          'them removes the only record of them. This cannot be undone. If any '
          'of them was a real sale, ring it up again first — it is money that '
          'is otherwise missing from the books.\n\nSales that are still being '
          'retried are not touched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<SyncBloc>().add(const SyncFailedSalesCleared());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AppPage(
      title: 'Sync',
      padBody: false,
      body: BlocConsumer<SyncBloc, SyncBlocState>(
        listener: (context, state) {
          if (state.phase == SyncPhase.error && state.errorMessage != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
          }
        },
        builder: (context, state) {
          final syncing = state.phase == SyncPhase.syncing;
          final hasBranch = _branchId != null;
          final isOnline = state.status.isOnline;

          return ListView(
            padding: AppPage.insets(context),
            children: [
              // ── Connection status ──
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: (isOnline ? colors.primary : colors.error).withValues(
                    alpha: 0.1,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isOnline ? colors.primary : colors.error)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isOnline
                            ? colors.primaryContainer
                            : colors.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isOnline ? Icons.cloud_done : Icons.cloud_off,
                        color: isOnline
                            ? colors.onPrimaryContainer
                            : colors.onErrorContainer,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isOnline ? 'Online' : 'Offline',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (state.status.lastSyncTime != null)
                            Text(
                              'Last sync: ${Formatters.dateTime(state.status.lastSyncTime!)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            )
                          else
                            Text(
                              'Never synced',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (syncing)
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Sales queue stats ──
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sales queue',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _statTile(
                            context,
                            state.status.pendingSalesCount,
                            'Pending',
                            colors.secondary,
                          ),
                          _statTile(
                            context,
                            state.status.failedSalesCount -
                                state.status.rejectedSalesCount,
                            'Retrying',
                            colors.error,
                          ),
                          _statTile(
                            context,
                            state.status.rejectedSalesCount,
                            'Refused',
                            colors.error,
                          ),
                        ],
                      ),
                      // A refused sale is not a sale that failed to send. The
                      // server read it and said no, so it is not being sent
                      // again and will sit here until someone decides.
                      if (state.status.rejectedSalesCount > 0) ...[
                        const SizedBox(height: 12),
                        Text(
                          'The server refused these and will refuse them '
                          'again, so they are no longer being sent. Usually '
                          'the till had no open session, or the session '
                          'belonged to another branch. Re-ring the ones that '
                          'were real sales, then clear them below.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Laundry is its own queue only where a business does laundry.
              // Everywhere else the card was three zeros taking up a screen.
              if (state.status.pendingLaundryCount > 0 ||
                  state.status.failedLaundryCount > 0)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Laundry queue',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _statTile(
                              context,
                              state.status.pendingLaundryCount,
                              'Pending',
                              colors.secondary,
                            ),
                            _statTile(
                              context,
                              state.status.failedLaundryCount,
                              'Failed',
                              colors.error,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

              // The last push, as a line rather than a card of its own: it is
              // history, not something waiting to be done.
              if (state.status.lastAcceptedCount > 0 ||
                  state.status.lastRejectedCount > 0) ...[
                const SizedBox(height: 12),
                Text(
                  'Last push: ${state.status.lastAcceptedCount} accepted, '
                  '${state.status.lastRejectedCount} refused',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 24),

              // Four buttons, and two of them did a part of what another
              // one already did: Quick Sync sends the queue and fetches what is
              // new, so Push Queue and Sync Changes were each half of it. A
              // cashier cannot tell "Full Sync" from "Sync Changes" from "Quick
              // Sync", and nothing on the screen told them.
              _actionButton(
                icon: Icons.sync,
                label: 'Sync now',
                onPressed: syncing
                    ? null
                    : () => context.read<SyncBloc>().add(const SyncTriggered()),
                filled: true,
              ),
              const SizedBox(height: 8),
              Text(
                'Sends anything waiting, then fetches what has changed',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),

              // Sending alone still earns its place when there is something to
              // send and the catalogue does not matter: it names the number, so
              // it says what pressing it does.
              if (state.status.pendingCount > 0) ...[
                _actionButton(
                  icon: Icons.upload,
                  label:
                      'Send ${state.status.pendingCount} waiting '
                      '${state.status.pendingCount == 1 ? 'sale' : 'sales'} only',
                  onPressed: syncing
                      ? null
                      : () => context.read<SyncBloc>().add(
                          const SyncPushRequested(),
                        ),
                ),
                const SizedBox(height: 12),
              ],

              _actionButton(
                icon: Icons.cloud_download,
                label: 'Download everything again',
                onPressed: (syncing || !hasBranch)
                    ? null
                    : () => _confirmFullSync(context),
              ),

              if (state.status.rejectedSalesCount > 0) ...[
                const SizedBox(height: 12),
                _actionButton(
                  icon: Icons.delete_sweep_outlined,
                  label:
                      'Discard ${state.status.rejectedSalesCount} refused sale'
                      '${state.status.rejectedSalesCount == 1 ? '' : 's'}',
                  onPressed: syncing
                      ? null
                      : () => _confirmClearFailed(context),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _statTile(BuildContext context, int value, String label, Color color) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: value > 0 ? color : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool filled = false,
  }) {
    if (filled) {
      return SizedBox(
        height: 48,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
          label: Text(label),
        ),
      );
    }
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label),
      ),
    );
  }
}
