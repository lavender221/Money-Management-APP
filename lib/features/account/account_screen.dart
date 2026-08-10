import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../core/theme.dart';
import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';

/// 帳戶總覽分頁（由 [HomeShell] 掛載）：上方是總額/總資產/總負債卡片，
/// 下方依帳戶類型分組列出每個帳戶目前餘額（初始餘額 + 名下所有交易的
/// 增減，見 [accountBalancesProvider]）。右上角眼睛圖示可以整頁隱藏
/// 金額（截圖給別人看的時候用），「+」新增帳戶。
///
/// 參考圖片是財務管家風格的深色帳戶總覽（含多幣別加總、信用卡子帳戶、
/// 月度長條圖），這裡沿用它「總額卡片＋依類型分組列表」的版面骨架，但
/// 套用本 App 既有的淺色 Claude 主題色票；多幣別換算、信用卡子帳戶／
/// 回饋試算、月度長條圖都超出目前 MVP 範圍（PRD 明確列為 V2），沒有做。
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _amountsHidden = false;

  Future<void> _openAddDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AccountFormDialog(),
    );
  }

  Future<void> _openEditDialog(Account account) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AccountFormDialog(existing: account),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountListProvider);
    final balances = ref.watch(accountBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '帳戶總覽',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: Icon(_amountsHidden ? Icons.visibility_off : Icons.visibility),
            tooltip: _amountsHidden ? '顯示金額' : '隱藏金額',
            onPressed: () => setState(() => _amountsHidden = !_amountsHidden),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '新增帳戶',
            onPressed: _openAddDialog,
          ),
        ],
      ),
      body: accountsAsync.when(
        data: (accounts) {
          if (accounts.isEmpty) {
            return const Center(child: Text('還沒有任何帳戶，點右上角「+」新增'));
          }

          final grouped = <AccountType, List<Account>>{};
          for (final account in accounts) {
            grouped.putIfAbsent(account.type, () => []).add(account);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            children: [
              _TotalCard(
                accounts: accounts,
                balances: balances,
                hidden: _amountsHidden,
              ),
              const SizedBox(height: 12),
              for (final type in AccountType.values)
                if (grouped[type] case final items? when items.isNotEmpty)
                  _AccountGroup(
                    type: type,
                    accounts: items,
                    balances: balances,
                    hidden: _amountsHidden,
                    onAccountTap: _openEditDialog,
                  ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('帳戶讀取失敗：$error')),
      ),
    );
  }
}

/// 總額／總資產／總負債卡片。資產＝所有帳戶正餘額加總，負債＝所有帳戶
/// 負餘額（例如信用卡刷卡後的欠款）加總的絕對值；不特別判斷帳戶類型，
/// 純粹看餘額正負號，適用任何帳戶類型變成負債（例如現金帳戶記超支）。
class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.accounts,
    required this.balances,
    required this.hidden,
  });

  final List<Account> accounts;
  final Map<int, int> balances;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    var assets = 0;
    var liabilities = 0;
    for (final account in accounts) {
      final balance = balances[account.id] ?? account.initialBalance;
      if (balance >= 0) {
        assets += balance;
      } else {
        liabilities += -balance;
      }
    }
    final net = assets - liabilities;
    final netColor = net >= 0 ? ClaudeColors.income : ClaudeColors.expense;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ClaudeColors.mutedIcon.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '總額 TWD',
            style: TextStyle(fontSize: 14, color: ClaudeColors.mutedIcon),
          ),
          const SizedBox(height: 4),
          Text(
            hidden ? '•••••' : '\$${formatCentsAsYuan(net)}',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: netColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _TotalStat(label: '總資產', value: assets, hidden: hidden, color: ClaudeColors.income),
              const SizedBox(width: 24),
              _TotalStat(label: '總負債', value: liabilities, hidden: hidden, color: ClaudeColors.expense),
            ],
          ),
        ],
      ),
    );
  }
}

class _TotalStat extends StatelessWidget {
  const _TotalStat({
    required this.label,
    required this.value,
    required this.hidden,
    required this.color,
  });

  final String label;
  final int value;
  final bool hidden;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: ClaudeColors.mutedIcon),
        ),
        const SizedBox(width: 6),
        Text(
          hidden ? '•••••' : '\$${formatCentsAsYuan(value)}',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }
}

/// 單一帳戶類型的分組：標題（類型名稱＋小計）＋底下每個帳戶一列。
class _AccountGroup extends StatelessWidget {
  const _AccountGroup({
    required this.type,
    required this.accounts,
    required this.balances,
    required this.hidden,
    required this.onAccountTap,
  });

  final AccountType type;
  final List<Account> accounts;
  final Map<int, int> balances;
  final bool hidden;
  final ValueChanged<Account> onAccountTap;

  @override
  Widget build(BuildContext context) {
    final subtotal = accounts.fold<int>(
      0,
      (sum, a) => sum + (balances[a.id] ?? a.initialBalance),
    );
    final subtotalColor = subtotal >= 0 ? ClaudeColors.ink : ClaudeColors.expense;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _accountTypeLabel(type),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ClaudeColors.mutedIcon,
                  ),
                ),
                Text(
                  hidden ? '•••••' : '\$${formatCentsAsYuan(subtotal)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: subtotalColor,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ClaudeColors.mutedIcon.withValues(alpha: 0.15)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < accounts.length; i++)
                  _AccountRow(
                    account: accounts[i],
                    balance: balances[accounts[i].id] ?? accounts[i].initialBalance,
                    hidden: hidden,
                    showDivider: i != accounts.length - 1,
                    onTap: () => onAccountTap(accounts[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.account,
    required this.balance,
    required this.hidden,
    required this.showDivider,
    required this.onTap,
  });

  final Account account;
  final int balance;
  final bool hidden;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final balanceColor = balance >= 0 ? ClaudeColors.ink : ClaudeColors.expense;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: ClaudeColors.mutedIcon.withValues(alpha: 0.12),
                  ),
                ),
              )
            : null,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _accountTypeColor(account.type),
              ),
              child: Icon(_accountTypeIcon(account.type), color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                account.name,
                style: const TextStyle(fontSize: 16, color: ClaudeColors.ink),
              ),
            ),
            Text(
              hidden ? '•••••' : '\$${formatCentsAsYuan(balance)}',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: balanceColor),
            ),
          ],
        ),
      ),
    );
  }
}

String _accountTypeLabel(AccountType type) => switch (type) {
      AccountType.cash => '現金',
      AccountType.bank => '銀行',
      AccountType.creditCard => '信用卡',
      AccountType.eWallet => '電子錢包',
    };

IconData _accountTypeIcon(AccountType type) => switch (type) {
      AccountType.cash => Icons.payments,
      AccountType.bank => Icons.account_balance,
      AccountType.creditCard => Icons.credit_card,
      AccountType.eWallet => Icons.account_balance_wallet,
    };

Color _accountTypeColor(AccountType type) => switch (type) {
      AccountType.cash => ClaudeColors.income,
      AccountType.bank => const Color(0xFF6E8AA6),
      AccountType.creditCard => ClaudeColors.expense,
      AccountType.eWallet => ClaudeColors.accent,
    };

/// 新增／編輯帳戶的小視窗：名稱＋初始餘額可以改；類型只有新增時能選，
/// 跟分類的「新增後類型鎖定」是同一個道理，避免跟已經記錄的交易分組
/// 語意衝突。編輯模式多一個「封存」——帳戶不能真的刪除（交易的
/// accountId 是必填外鍵），封存後從清單消失但歷史交易還在。
class _AccountFormDialog extends ConsumerStatefulWidget {
  const _AccountFormDialog({this.existing});

  final Account? existing;

  @override
  ConsumerState<_AccountFormDialog> createState() => _AccountFormDialogState();
}

class _AccountFormDialogState extends ConsumerState<_AccountFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;
  late AccountType _type;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _balanceController = TextEditingController(
      text: existing == null ? '0' : formatCentsAsYuan(existing.initialBalance),
    );
    _type = existing?.type ?? AccountType.cash;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final balanceYuan = double.tryParse(_balanceController.text) ?? 0;
    final balanceCents = (balanceYuan * 100).round();

    final repo = ref.read(accountRepositoryProvider);
    if (_isEditing) {
      await repo.update(
        id: widget.existing!.id,
        name: name,
        initialBalance: balanceCents,
      );
    } else {
      await repo.add(name: name, type: _type, initialBalance: balanceCents);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _archive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('封存帳戶'),
        content: Text('確定要封存「${widget.existing!.name}」嗎？封存後不會出現在帳戶清單跟記帳的帳戶選單，但歷史交易還會保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('封存'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(accountRepositoryProvider).archive(widget.existing!.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? '編輯帳戶' : '新增帳戶'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('accountNameField'),
            controller: _nameController,
            decoration: const InputDecoration(labelText: '名稱'),
            autofocus: true,
          ),
          const SizedBox(height: 12),
          if (_isEditing)
            Text('類型：${_accountTypeLabel(_type)}（新增後不能更改）')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in AccountType.values)
                  ChoiceChip(
                    label: Text(_accountTypeLabel(type)),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('accountBalanceField'),
            controller: _balanceController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: '初始餘額'),
          ),
          if (_isEditing) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _archive,
                icon: const Icon(Icons.archive_outlined, color: ClaudeColors.expense),
                label: const Text('封存這個帳戶', style: TextStyle(color: ClaudeColors.expense)),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(_isEditing ? '儲存' : '新增'),
        ),
      ],
    );
  }
}
