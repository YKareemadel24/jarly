/// New-jar wizard: three guided steps — goal or habit with a template, name
/// and look; amount with a live maths card; then deadline or cadence.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/hex_color.dart';
import '../../core/theme/jar_accents.dart';
import '../../core/theme/palette.dart';
import '../../data/settings_repository.dart' show supportedCurrencies;
import '../../domain/domain.dart';
import '../../services/haptics.dart';
import '../../state/providers.dart';
import '../../state/savings_controller.dart';
import '../widgets/jar_vessel.dart';
import '../widgets/pressable.dart';
import '../widgets/screen_container.dart';

const List<String> _accents = [
  'coral',
  'amber',
  'mint',
  'ocean',
  'berry',
  'clay',
];

const List<String> _emojis = ['✈️', '🏠', '📱', '🎁', '🌙', '🎉'];

const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _monthYear(DateTime date) =>
    '${_monthNames[date.month - 1]} ${date.year}';

const Map<String, String> _cadenceLabels = {
  'daily': 'Daily',
  'weekly': 'Weekly',
  'biweekly': 'Every 2 weeks',
  'monthly': 'Monthly',
};

class NewJarScreen extends ConsumerStatefulWidget {
  const NewJarScreen({super.key});

  @override
  ConsumerState<NewJarScreen> createState() => _NewJarScreenState();
}

class _NewJarScreenState extends ConsumerState<NewJarScreen> {
  int _step = 1;
  String _name = '';
  String _amount = '';
  String _accent = 'ocean';
  String _icon = '✈️';
  String _kind = kindGoal;
  String _deadline = '';
  String _cadence = 'weekly';
  int _gam3eyaMembers = 10;
  int _gam3eyaTurn = 5;
  String _gam3eyaCadence = 'monthly';
  DateTime _gam3eyaStart = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  bool _saving = false;
  String? _error;

  Gam3eyaConfig? _buildGam3eyaConfig(int? instalmentMinor) {
    if (instalmentMinor == null || instalmentMinor <= 0) return null;
    final pool = BigInt.from(instalmentMinor) * BigInt.from(_gam3eyaMembers);
    if (pool > BigInt.from(maxSafeInteger)) return null;
    final config = Gam3eyaConfig(
      memberCount: _gam3eyaMembers,
      yourTurn: _gam3eyaTurn.clamp(1, _gam3eyaMembers),
      instalmentAmount: instalmentMinor,
      cadence: _gam3eyaCadence,
      startDate: formatCalendarDate(_gam3eyaStart),
    );
    return isValidGam3eyaConfig(config) ? config : null;
  }

  List<JarTemplate> get _templates =>
      _kind == kindHabit ? habitTemplates : goalTemplates;

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(paletteProvider);
    final settings = ref.watch(settingsProvider).value;
    final currency = settings?.currency ?? 'USD';
    final format = ref.watch(moneyFormatterProvider);
    final amountValue = parseAmountInput(_amount);
    final deadlineValid = isValidOptionalDeadline(_deadline);
    final currencySymbol =
        supportedCurrencies
            .where((item) => item.code == currency)
            .firstOrNull
            ?.symbol ??
        currency;
    final accentHex = accentFor(_accent, palette);
    final accentColor = parseHex(accentHex);
    final isHabit = _kind == kindHabit;
    final isGam3eya = _kind == kindGam3eya;
    final gam3eyaConfig = isGam3eya ? _buildGam3eyaConfig(amountValue) : null;
    final stepValid = switch (_step) {
      1 => _name.trim().isNotEmpty,
      2 => isGam3eya ? gam3eyaConfig != null : amountValue != null,
      _ =>
        isHabit
            ? true
            : isGam3eya
            ? gam3eyaConfig != null
            : deadlineValid,
    };

    void goBack() {
      if (_saving) return;
      if (_step == 1) {
        context.pop();
        return;
      }
      Haptics.tap();
      setState(() => _step -= 1);
    }

    Future<void> next() async {
      if (!stepValid || _saving) return;
      if (_step < 3) {
        Haptics.tap();
        setState(() => _step += 1);
        return;
      }
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        final id = await ref
            .read(savingsProvider.notifier)
            .addJar(
              JarInput(
                name: _name.trim(),
                target: isGam3eya
                    ? gam3eyaConfig!.totalPoolMinor
                    : amountValue!,
                accent: _accent,
                icon: _icon,
                kind: _kind,
                habitCadence: isHabit ? _cadence : null,
                gam3eya: isGam3eya ? gam3eyaConfig : null,
                deadline: isHabit || isGam3eya ? '' : _deadline,
                streak: isHabit ? 0 : null,
              ),
            );
        if (!context.mounted) return;
        Haptics.tap();
        context.replace('/jar/$id');
      } on StoreException catch (caught) {
        if (mounted) setState(() => _error = caught.message);
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }

    final previewName = _name.trim().isEmpty
        ? (isHabit
              ? 'A little, often'
              : isGam3eya
              ? 'Gam3eya circle'
              : 'A goal to grow')
        : _name.trim();
    final previewSubtitle = isGam3eya
        ? (gam3eyaConfig != null
              ? 'Pool ${format(gam3eyaConfig.totalPoolMinor)} · Turn ${gam3eyaConfig.yourTurn}/${gam3eyaConfig.memberCount}'
              : '$_gam3eyaMembers members · Turn $_gam3eyaTurn')
        : amountValue != null
        ? (isHabit
              ? '${format(amountValue)} ${habitCadencePhrase(_cadence)}'
              : 'Target ${format(amountValue)}')
        : (isHabit ? 'Build a saving rhythm.' : 'Give it somewhere to grow.');
    final finishLabel = isHabit
        ? 'Start the habit'
        : isGam3eya
        ? 'Start the Gam3eya'
        : 'Put it on the shelf';

    final screen = ScreenContainer(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 38),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Pressable(
                  onTap: goBack,
                  semantics: _step == 1 ? 'Go back' : 'Previous step',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.border),
                      borderRadius: BorderRadius.circular(15),
                      color: palette.surface,
                    ),
                    child: Icon(
                      Icons.arrow_back,
                      color: palette.foreground,
                      size: 20,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'NEW JAR',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 10,
                    letterSpacing: 1.35,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    for (final dot in [1, 2, 3])
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(left: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dot <= _step ? accentColor : palette.border,
                        ),
                      ),
                  ],
                ),
              ],
            ),

            // Live preview
            Container(
              margin: const EdgeInsets.only(top: 20),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  JarVessel(
                    accent: accentFor(_accent, palette),
                    icon: _icon,
                    progress: 0,
                    size: JarVesselSize.medium,
                    label: '0%',
                    showMilestones: false,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'YOUR NEW JAR',
                          style: TextStyle(
                            color: palette.muted,
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          previewName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 21,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          previewSubtitle,
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 12,
                            height: 17 / 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_step == 1) ...[
              _title(palette, 'What are you\nsaving for?'),
              _sub(
                palette,
                'Pick a starting point or type your own. You can shape everything else after.',
              ),
              _label(palette, 'WHAT KIND OF JAR?'),
              Row(
                children: [
                  Expanded(
                    child: _kindCard(
                      palette,
                      kindGoal,
                      Icons.flag,
                      'Goal',
                      'A target',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _kindCard(
                      palette,
                      kindHabit,
                      Icons.repeat,
                      'Habit',
                      'A rhythm',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _kindCard(
                      palette,
                      kindGam3eya,
                      Icons.groups_rounded,
                      'Gam3eya',
                      'A circle',
                    ),
                  ),
                ],
              ),
              _label(palette, 'START WITH A TEMPLATE'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final template in _templates)
                    _templateChip(palette, template),
                ],
              ),
              _label(palette, 'NAME YOUR JAR'),
              _textField(
                palette,
                value: _name,
                onChanged: (value) => setState(() => _name = value),
                hint: isHabit
                    ? 'Or name your habit — e.g. Spare change'
                    : 'Or type your own — e.g. New laptop',
                maxLength: 60,
                autofocus: true,
                semantics: 'Jar name',
              ),
              _label(palette, 'CHOOSE AN EMOJI'),
              Row(
                children: [
                  for (final candidate in _emojis)
                    Expanded(
                      child: Pressable(
                        onTap: () {
                          Haptics.tap();
                          setState(() => _icon = candidate);
                        },
                        semantics: 'Choose $candidate icon',
                        child: Container(
                          height: 43,
                          margin: EdgeInsets.only(
                            right: candidate == _emojis.last ? 0 : 8,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _icon == candidate
                                  ? accentColor
                                  : palette.border,
                              width: _icon == candidate ? 1.5 : 1,
                            ),
                            color: _icon == candidate
                                ? hexAlpha(accentHex, '22')
                                : palette.surface,
                          ),
                          child: Text(
                            candidate,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              _label(palette, 'CHOOSE A JAR COLOUR'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final candidate in _accents)
                    Pressable(
                      onTap: () {
                        Haptics.tap();
                        setState(() => _accent = candidate);
                      },
                      semantics: 'Choose $candidate jar color',
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: parseHex(jarAccent[candidate]!),
                          borderRadius: BorderRadius.circular(15),
                          border: _accent == candidate
                              ? Border.all(color: palette.surface, width: 3)
                              : null,
                          boxShadow: _accent == candidate
                              ? const [
                                  BoxShadow(
                                    color: Color(0x334A3324),
                                    blurRadius: 5,
                                    offset: Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: _accent == candidate
                            ? const Icon(
                                Icons.check,
                                color: Color(0xFFFFFDF9),
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ],

            if (_step == 2 && isGam3eya) ...[
              _title(palette, 'Set up your\nGam3eya'),
              _sub(
                palette,
                'Enter your instalment, circle size, and payout turn.',
              ),
              _label(palette, 'INSTALMENT AMOUNT'),
              _amountBox(
                palette,
                currencySymbol: currencySymbol,
                value: _amount,
                onChanged: (value) => setState(() => _amount = value),
              ),
              if (amountValue == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    amountInputHelp,
                    style: TextStyle(color: palette.error, fontSize: 12),
                  ),
                )
              else if (gam3eyaConfig == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Total pool exceeds the supported savings limit.',
                    style: TextStyle(color: palette.error, fontSize: 12),
                  ),
                ),
              _label(palette, 'MEMBERS IN CIRCLE'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final count in [5, 6, 8, 10, 12])
                    _numberChip(
                      palette,
                      label: '$count',
                      selected: _gam3eyaMembers == count,
                      semantics: '$count members',
                      onTap: () => setState(() {
                        _gam3eyaMembers = count;
                        if (_gam3eyaTurn > count) _gam3eyaTurn = count;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _stepperRow(
                palette,
                label: 'Total members',
                value: _gam3eyaMembers,
                min: minGam3eyaMembers,
                max: maxGam3eyaMembers,
                onChanged: (next) => setState(() {
                  _gam3eyaMembers = next;
                  if (_gam3eyaTurn > next) _gam3eyaTurn = next;
                }),
              ),
              _label(palette, 'YOUR PAYOUT TURN'),
              const SizedBox(height: 8),
              _stepperRow(
                palette,
                label: 'Turn',
                value: _gam3eyaTurn,
                min: 1,
                max: _gam3eyaMembers,
                onChanged: (next) => setState(() => _gam3eyaTurn = next),
              ),
              if (gam3eyaConfig != null)
                _gam3eyaSummaryCard(palette, format, gam3eyaConfig),
            ],

            if (_step == 2 && !isGam3eya) ...[
              _title(
                palette,
                isHabit
                    ? 'How much each time?'
                    : 'How much does\n${_name.trim().isEmpty ? 'it' : _name.trim()} need?',
              ),
              _sub(
                palette,
                isHabit
                    ? 'This is your per-period amount, not a lifetime finish line.'
                    : 'Give the jar a real finish line. Exact cents are welcome.',
              ),
              _label(palette, isHabit ? 'PER-PERIOD AMOUNT' : 'TARGET AMOUNT'),
              _amountBox(
                palette,
                currencySymbol: currencySymbol,
                value: _amount,
                onChanged: (value) => setState(() => _amount = value),
              ),
              if (amountValue == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    amountInputHelp,
                    style: TextStyle(color: palette.error, fontSize: 12),
                  ),
                ),
              _mathsCard(palette, format, amountValue),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  'Saving Jar records your progress. It never moves your money.',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 11,
                    height: 16 / 11,
                  ),
                ),
              ),
            ],

            if (_step == 3 && !isHabit && !isGam3eya) ...[
              _title(palette, 'When do you\nwant it?'),
              _sub(
                palette,
                'A deadline is optional. Skip it if the goal can take its time.',
              ),
              _label(palette, 'DEADLINE PRESETS'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final months in [3, 6, 12])
                    _presetChip(
                      palette,
                      months == 12 ? '1 year' : '$months months',
                      _monthYear(
                        DateTime(
                          DateTime.now().year,
                          DateTime.now().month + months,
                          1,
                        ),
                      ),
                    ),
                  _presetChip(palette, 'No deadline', ''),
                ],
              ),
              _label(palette, 'CUSTOM DATE OR MONTH-YEAR'),
              Container(
                margin: const EdgeInsets.only(top: 9),
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today, size: 18, color: palette.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _WizardTextField(
                        palette: palette,
                        value: _deadline,
                        onChanged: (value) => setState(() => _deadline = value),
                        hint: 'YYYY-MM-DD or December 2026',
                        maxLength: 40,
                        semantics: 'Custom deadline',
                        fontSize: 14,
                      ),
                    ),
                    Pressable(
                      onTap: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: now,
                          firstDate: now,
                          lastDate: DateTime(now.year + 30),
                        );
                        if (picked == null || !mounted) return;
                        setState(() {
                          _deadline =
                              '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                        });
                      },
                      semantics: 'Pick a deadline date',
                      child: Icon(
                        Icons.event,
                        size: 20,
                        color: palette.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!deadlineValid)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    deadlineInputHelp,
                    style: TextStyle(color: palette.error, fontSize: 12),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  'Saving Jar records your progress. It never moves your money.',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 11,
                    height: 16 / 11,
                  ),
                ),
              ),
            ],

            if (_step == 3 && isGam3eya) ...[
              _title(palette, 'Schedule &\npayout date'),
              _sub(
                palette,
                'Choose how often you pay in and when the first round starts.',
              ),
              _label(palette, 'INSTALMENT CADENCE'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final candidate in gam3eyaCadences)
                    _gam3eyaCadenceChip(palette, candidate, accentHex),
                ],
              ),
              _label(palette, 'FIRST INSTALMENT DATE'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _numberChip(
                    palette,
                    label: 'Today',
                    selected:
                        formatCalendarDate(_gam3eyaStart) ==
                        formatCalendarDate(DateTime.now()),
                    semantics: 'Start today',
                    onTap: () => setState(() {
                      final now = DateTime.now();
                      _gam3eyaStart = DateTime(now.year, now.month, now.day);
                    }),
                  ),
                  _numberChip(
                    palette,
                    label: '1st next month',
                    selected:
                        formatCalendarDate(_gam3eyaStart) ==
                        formatCalendarDate(
                          DateTime(
                            DateTime.now().year,
                            DateTime.now().month + 1,
                            1,
                          ),
                        ),
                    semantics: 'Start on the first of next month',
                    onTap: () => setState(() {
                      final now = DateTime.now();
                      _gam3eyaStart = DateTime(now.year, now.month + 1, 1);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Pressable(
                semantics:
                    'Change start date, currently ${DateFormat.yMMMd().format(_gam3eyaStart)}',
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _gam3eyaStart,
                    firstDate: DateTime(now.year - 2),
                    lastDate: DateTime(now.year + 10),
                  );
                  if (picked == null || !mounted) return;
                  setState(() {
                    _gam3eyaStart = DateTime(
                      picked.year,
                      picked.month,
                      picked.day,
                    );
                  });
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 18,
                        color: palette.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          DateFormat.yMMMd().format(_gam3eyaStart),
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(Icons.event, size: 20, color: palette.primary),
                    ],
                  ),
                ),
              ),
              if (gam3eyaConfig != null)
                _gam3eyaSummaryCard(palette, format, gam3eyaConfig),
            ],

            if (_step == 3 && isHabit) ...[
              _title(palette, 'How often?'),
              _sub(
                palette,
                'Pick a rhythm you can keep. You can change the pace any time — jars are patient.',
              ),
              _label(palette, 'CADENCE'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final candidate in cadences)
                    _cadenceChip(palette, candidate, accentHex),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  'Every deposit in the period counts once toward your streak.',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 11,
                    height: 16 / 11,
                  ),
                ),
              ),
            ],

            // Continue / create
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: palette.error)),
              ),
            Opacity(
              opacity: stepValid && !_saving ? 1 : 0.45,
              child: Pressable(
                onTap: next,
                enabled: stepValid && !_saving,
                semantics: _step == 3 ? finishLabel : 'Continue',
                child: Container(
                  margin: const EdgeInsets.only(top: 26),
                  constraints: const BoxConstraints(minHeight: 54),
                  decoration: BoxDecoration(
                    color: palette.primary,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _saving
                            ? 'Saving…'
                            : _step == 3
                            ? finishLabel
                            : 'Continue',
                        style: const TextStyle(
                          color: Color(0xFFFFFDF9),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _step == 3 ? Icons.arrow_forward : Icons.arrow_downward,
                        color: const Color(0xFFFFFDF9),
                        size: 19,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return AbsorbPointer(absorbing: _saving, child: screen);
  }

  Widget _amountBox(
    Palette palette, {
    required String currencySymbol,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 9),
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Text(
            currencySymbol,
            style: TextStyle(
              color: palette.primary,
              fontSize: 24,
              fontFamily: 'Bricolage Grotesque',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _WizardAmountField(
              palette: palette,
              value: value,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mathsCard(Palette palette, String Function(int) format, int? amount) {
    final String headline;
    final String body;
    if (_kind == kindHabit) {
      if (amount == null) {
        headline = 'The amount matters less than showing up.';
        body = 'You can change the pace any time — jars are patient.';
      } else {
        final multiplier = switch (_cadence) {
          'daily' => 365,
          'weekly' => 52,
          'biweekly' => 26,
          _ => 12,
        };
        final yearly = BigInt.from(amount) * BigInt.from(multiplier);
        final yearlyText = yearly <= BigInt.from(maxSafeInteger)
            ? ' = ${format(yearly.toInt())} a year'
            : '';
        headline = '${format(amount)} ${habitCadencePhrase(_cadence)}';
        body =
            '$yearlyText\nYou can change the pace any time — jars are patient.';
      }
    } else {
      headline = amount == null
          ? 'Give it somewhere to grow.'
          : '${format(amount)} is your target.';
      body = 'The amount matters less than showing up. You can shape the deadline next.';
    }
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            body,
            style: TextStyle(
              color: palette.muted,
              fontSize: 12.5,
              height: 18 / 12.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _templateChip(Palette palette, JarTemplate template) {
    final selected = _name.trim() == template.name;
    return Pressable(
      onTap: () {
        Haptics.tap();
        setState(() {
          _name = template.name;
          _accent = template.accent;
          _icon = template.icon;
          if (template.kind == kindGam3eya) {
            _kind = kindGam3eya;
          } else if (_kind == kindGam3eya) {
            _kind = kindGoal;
          }
        });
      },
      semantics: 'Use ${template.name} template',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? hexAlpha(jarAccent[template.accent]!, '22')
              : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected
                ? parseHex(jarAccent[template.accent]!)
                : palette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(template.icon, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            Text(
              template.name,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetChip(Palette palette, String label, String value) {
    final selected = _deadline == value;
    return Pressable(
      onTap: () {
        Haptics.tap();
        setState(() {
          _deadline = value;
          _error = null;
        });
      },
      semantics: value.isEmpty ? 'No deadline' : '$label deadline',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFFFFFDF9) : palette.muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _cadenceChip(Palette palette, String candidate, String accentHex) {
    final selected = _cadence == candidate;
    return Pressable(
      onTap: () {
        Haptics.tap();
        setState(() => _cadence = candidate);
      },
      semantics: '$candidate cadence',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? hexAlpha(accentHex, '22') : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? parseHex(accentHex) : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: Text(
            _cadenceLabels[candidate] ?? candidate,
            style: TextStyle(
              color: selected ? parseHex(accentHex) : palette.muted,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _kindCard(
    Palette palette,
    String value,
    IconData icon,
    String title,
    String note,
  ) {
    final active = _kind == value;
    return Pressable(
      onTap: () {
        Haptics.tap();
        setState(() {
          _kind = value;
          if (value == kindGam3eya && _name.trim().isEmpty) {
            _name = 'Gam3eya';
            _accent = 'amber';
            _icon = '🤝';
          }
          _error = null;
        });
      },
      semantics: '$value jar',
      child: Container(
        constraints: const BoxConstraints(minHeight: 78),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: active ? palette.primary : palette.border),
          color: active ? palette.primary : palette.surface,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 19,
              color: active ? const Color(0xFFFFFDF9) : palette.muted,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active ? const Color(0xFFFFFDF9) : palette.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: active ? const Color(0xFFE8D9C8) : palette.muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numberChip(
    Palette palette, {
    required String label,
    required bool selected,
    required String semantics,
    required VoidCallback onTap,
  }) {
    return Pressable(
      onTap: () {
        Haptics.tap();
        onTap();
      },
      semantics: semantics,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? palette.primary : palette.border,
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.background : palette.foreground,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _gam3eyaCadenceChip(
    Palette palette,
    String candidate,
    String accentHex,
  ) {
    final selected = _gam3eyaCadence == candidate;
    return Pressable(
      onTap: () {
        Haptics.tap();
        setState(() => _gam3eyaCadence = candidate);
      },
      semantics: '$candidate Gam3eya cadence',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? hexAlpha(accentHex, '22') : palette.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? parseHex(accentHex) : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            _cadenceLabels[candidate] ?? candidate,
            style: TextStyle(
              color: selected ? palette.foreground : palette.muted,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepperRow(
    Palette palette, {
    required String label,
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Pressable(
            enabled: value > min,
            semantics: 'Decrease $label',
            onTap: () {
              if (value <= min) return;
              Haptics.tap();
              onChanged(value - 1);
            },
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Icon(
                Icons.remove,
                color: value > min ? palette.foreground : palette.muted,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Text(
            '$value',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 14),
          Pressable(
            enabled: value < max,
            semantics: 'Increase $label',
            onTap: () {
              if (value >= max) return;
              Haptics.tap();
              onChanged(value + 1);
            },
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Icon(
                Icons.add,
                color: value < max ? palette.foreground : palette.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gam3eyaSummaryCard(
    Palette palette,
    String Function(int) format,
    Gam3eyaConfig config,
  ) {
    final payout = gam3eyaDateForRound(config, config.yourTurn);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Text(
            'Total pool: ${format(config.totalPoolMinor)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            payout != null
                ? 'Your turn #${config.yourTurn} of ${config.memberCount} · '
                      'Payout ${DateFormat.yMMMd().format(payout)}'
                : 'Your turn #${config.yourTurn} of ${config.memberCount}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(Palette palette, String text) => Padding(
    padding: const EdgeInsets.only(top: 23),
    child: Text(
      text,
      style: TextStyle(
        color: palette.foreground,
        fontSize: 29,
        height: 34 / 29,
      ),
    ),
  );

  Widget _sub(Palette palette, String text) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 310),
      child: Text(
        text,
        style: TextStyle(color: palette.muted, fontSize: 13, height: 19 / 13),
      ),
    ),
  );

  Widget _label(Palette palette, String text) => Padding(
    padding: const EdgeInsets.only(top: 25),
    child: Text(
      text,
      style: TextStyle(
        color: palette.muted,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.05,
        fontSize: 10,
      ),
    ),
  );

  Widget _textField(
    Palette palette, {
    required String value,
    required ValueChanged<String> onChanged,
    required String hint,
    required String semantics,
    int? maxLength,
    bool autofocus = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 9),
      constraints: const BoxConstraints(minHeight: 54),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Center(
        child: _WizardTextField(
          palette: palette,
          value: value,
          onChanged: onChanged,
          hint: hint,
          maxLength: maxLength,
          autofocus: autofocus,
          semantics: semantics,
          fontSize: 16,
        ),
      ),
    );
  }
}

class _WizardTextField extends StatefulWidget {
  const _WizardTextField({
    required this.palette,
    required this.value,
    required this.onChanged,
    required this.hint,
    required this.semantics,
    this.maxLength,
    this.autofocus = false,
    this.fontSize = 15,
  });

  final Palette palette;
  final String value;
  final ValueChanged<String> onChanged;
  final String hint;
  final String semantics;
  final int? maxLength;
  final bool autofocus;
  final double fontSize;

  @override
  State<_WizardTextField> createState() => _WizardTextFieldState();
}

class _WizardTextFieldState extends State<_WizardTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(_WizardTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _controller.text != widget.value) {
      _controller
        ..text = widget.value
        ..selection = TextSelection.collapsed(offset: widget.value.length);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semantics,
      child: TextField(
        autofocus: widget.autofocus,
        controller: _controller,
        onChanged: widget.onChanged,
        maxLength: widget.maxLength,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(color: widget.palette.muted, fontSize: 15),
          border: InputBorder.none,
          counterText: '',
          isDense: true,
        ),
        style: TextStyle(
          color: widget.palette.foreground,
          fontSize: widget.fontSize,
        ),
      ),
    );
  }
}

class _WizardAmountField extends StatefulWidget {
  const _WizardAmountField({
    required this.palette,
    required this.value,
    required this.onChanged,
  });

  final Palette palette;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_WizardAmountField> createState() => _WizardAmountFieldState();
}

class _WizardAmountFieldState extends State<_WizardAmountField> {
  final _focus = FocusNode();
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(_WizardAmountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _controller.text != widget.value) {
      _controller
        ..text = widget.value
        ..selection = TextSelection.collapsed(offset: widget.value.length);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: '0',
        hintStyle: TextStyle(color: widget.palette.muted),
        border: InputBorder.none,
        isDense: true,
      ),
      style: TextStyle(
        color: widget.palette.foreground,
        fontSize: 26,
        fontFamily: 'Bricolage Grotesque',
      ),
    );
  }
}
