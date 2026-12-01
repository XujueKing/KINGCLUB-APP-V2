import 'package:flutter/material.dart';

import '../media/cached_media_image.dart';

const memberRecordsBackground = Color(0xFF121212);
const memberRecordsPanel = Color(0xFF202020);
const memberRecordsLine = Color(0xFF37332E);
const memberRecordsAccent = Color(0xFFD0C0A5);
const memberRecordsMuted = Color(0xFFB5AFA6);
const memberRecordMetadata = TextStyle(color: memberRecordsMuted, fontSize: 12);
const memberRecordTitle = TextStyle(
  color: Colors.white,
  fontSize: 17,
  fontWeight: FontWeight.w700,
);
const memberRecordChevron = Icon(
  Icons.chevron_right,
  color: memberRecordsAccent,
  size: 17,
);

class MemberRecordPanel extends StatelessWidget {
  const MemberRecordPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: memberRecordsPanel,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class MemberRecordStatus extends StatelessWidget {
  const MemberRecordStatus(this.label, {super.key, this.muted = false});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: muted ? const Color(0xFF30302F) : const Color(0xFF363027),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: muted ? const Color(0xFFCBC4BC) : const Color(0xFFE1CAAA),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class MemberRecordVenue extends StatelessWidget {
  const MemberRecordVenue(this.name, {super.key, this.logo});

  final String name;
  final String? logo;

  @override
  Widget build(BuildContext context) {
    final source =
        logo ??
        (name.replaceAll(' ', '').toUpperCase().startsWith('KINGCLUB')
            ? 'assets/legacy/aa/kingclub-store.png'
            : null);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 19,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: switch (source) {
              null => const Icon(
                Icons.storefront_outlined,
                size: 17,
                color: memberRecordsAccent,
              ),
              final asset when asset.startsWith('assets/') => Image.asset(
                asset,
                fit: BoxFit.cover,
              ),
              final url => CachedMediaImage(url),
            },
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            name,
            style: const TextStyle(color: Color(0xFFDDD5C9), fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class MemberRecordFilters extends StatelessWidget {
  const MemberRecordFilters({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: memberRecordsLine)),
      ),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: Semantics(
                selected: selected == index,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => onSelected(index),
                        style: TextButton.styleFrom(
                          foregroundColor: selected == index
                              ? memberRecordsAccent
                              : memberRecordsMuted,
                          padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                          minimumSize: const Size(0, 46),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: const RoundedRectangleBorder(),
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: selected == index
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                    if (selected == index)
                      const IgnorePointer(
                        child: SizedBox(
                          width: 21,
                          height: 2,
                          child: ColoredBox(color: memberRecordsAccent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class MemberRecordHeading extends StatelessWidget {
  const MemberRecordHeading({
    super.key,
    required this.title,
    required this.status,
    required this.venue,
    this.poster,
  });

  final String title;
  final Widget status;
  final Widget venue;
  final Widget? poster;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (poster != null) ...[
        SizedBox.square(
          dimension: 76,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: poster,
          ),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            status,
            const SizedBox(height: 5),
            Text(title, style: memberRecordTitle.copyWith(fontSize: 18)),
            const SizedBox(height: 4),
            venue,
          ],
        ),
      ),
    ],
  );
}

class MemberRecordField extends StatelessWidget {
  const MemberRecordField(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 100),
          child: Text(
            label,
            style: memberRecordMetadata.copyWith(fontSize: 13),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SelectableText(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

class MemberConsumptionCard extends StatelessWidget {
  const MemberConsumptionCard({
    super.key,
    required this.venue,
    required this.status,
    required this.title,
    required this.time,
    required this.amountLabel,
    required this.amount,
    this.source,
    this.onTap,
  });

  final Widget venue;
  final Widget status;
  final String title, time, amountLabel, amount;
  final String? source;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MemberRecordPanel(
    onTap: onTap,
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: venue),
            const SizedBox(width: 10),
            Flexible(
              child: Align(alignment: Alignment.centerRight, child: status),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: memberRecordTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(time, style: memberRecordMetadata),
                ],
              ),
            ),
            if (onTap != null) memberRecordChevron,
          ],
        ),
        const Divider(height: 22, color: memberRecordsLine),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (source != null)
              Expanded(child: Text(source!, style: memberRecordMetadata)),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$amountLabel  ',
                      style: memberRecordMetadata,
                    ),
                    TextSpan(text: amount, style: memberRecordTitle),
                  ],
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

String memberRecordDate(BuildContext context, DateTime date) {
  final time = date.toLocal();
  final material = MaterialLocalizations.of(context);
  final shortDate = Localizations.localeOf(context).languageCode == 'zh'
      ? '${time.month}月${time.day}日'
      : material.formatShortDate(time);
  return '$shortDate ${material.formatTimeOfDay(TimeOfDay.fromDateTime(time), alwaysUse24HourFormat: true)}';
}
