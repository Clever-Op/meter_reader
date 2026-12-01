import 'package:flutter/material.dart';
import 'models.dart';
import 'screens_home.dart';
import 'ui.dart';

bool _readThisMonth(Customer c) {
  final now = DateTime.now();
  final l = c.last;
  return l != null && l.date.year == now.year && l.date.month == now.month;
}

/// Schematic board of distribution boxes. No GPS, no map service: a box lights up
/// when every subscriber in it has been read this month.
class BoxesScreen extends StatelessWidget {
  const BoxesScreen({super.key});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: ListenableBuilder(
          listenable: S,
          builder: (_, __) {
            final loose = S.customers.where((c) => c.boxId == null || !S.boxes.any((b) => b.id == c.boxId)).toList();
            final ready = S.boxes.where((b) {
              final m = S.customers.where((c) => c.boxId == b.id).toList();
              return m.isNotEmpty && m.every(_readThisMonth);
            }).length;
            return Scaffold(
              appBar: AppBar(title: Text(t('boxes')), actions: [
                if (S.isOwner) IconButton(icon: Icon(ic('plus')), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BoxForm()))),
              ]),
              body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
                HeroCard(
                    label: t('boxes_ready'),
                    value: '$ready / ${S.boxes.length}',
                    sub: t('boxes_hint'),
                    progress: S.boxes.isEmpty ? 0 : ready / S.boxes.length),
                const SizedBox(height: 12),
                if (S.boxes.isEmpty) emptyState(ic('users'), t('no_boxes')),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.25,
                  children: [for (final b in S.boxes) _tile(context, b)],
                ),
                if (loose.isNotEmpty) ...[
                  secTitle(t('no_box')),
                  Panel(child: Text('${loose.length} ${t('customers_word')}', style: const TextStyle(color: kMuted))),
                ],
              ]),
            );
          },
        ),
      );

  Widget _tile(BuildContext context, BoxRec b) {
    final m = S.customers.where((c) => c.boxId == b.id).toList();
    final done = m.where(_readThisMonth).length;
    final all = m.isNotEmpty && done == m.length;
    final col = all ? kGood : (done > 0 ? kWarn : kMuted);
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoxDetail(b.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: all ? kGood.withValues(alpha: .10) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: col.withValues(alpha: all ? .9 : .35), width: all ? 2 : 1.2),
            boxShadow: all ? [BoxShadow(color: kGood.withValues(alpha: .35), blurRadius: 16)] : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(all ? icf('check') : ic('zap'), color: col, size: 20),
            const SizedBox(width: 6),
            Expanded(child: Text(b.number, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: all ? kGood : kInk))),
          ]),
          if (b.area.isNotEmpty) Text(b.area, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kMuted, fontSize: 13)),
          const Spacer(),
          Text(all ? t('invoices_ready') : '$done / ${m.length}', style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 6),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: m.isEmpty ? 0 : done / m.length, minHeight: 5, color: col, backgroundColor: col.withValues(alpha: .15))),
        ]),
      ),
    );
  }
}

class BoxDetail extends StatelessWidget {
  const BoxDetail(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: ListenableBuilder(
          listenable: S,
          builder: (_, __) {
            final b = S.boxes.where((x) => x.id == id).firstOrNull;
            if (b == null) return const Scaffold();
            final m = S.customers.where((c) => c.boxId == id).toList();
            return Scaffold(
              appBar: AppBar(title: Text('${t('box')} ${b.number}'), actions: [
                if (S.isOwner) IconButton(icon: Icon(ic('edit')), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BoxForm(b: b)))),
              ]),
              body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
                if (b.area.isNotEmpty || b.details.isNotEmpty)
                  Panel(child: Column(children: [if (b.area.isNotEmpty) Kv(t('area'), b.area), if (b.details.isNotEmpty) Kv(t('details'), b.details)])),
                const SizedBox(height: 8),
                for (final c in m)
                  Panel(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerScreen(c.id))),
                      child: Row(children: [
                        Icon(_readThisMonth(c) ? icf('check') : ic('clock'), color: _readThisMonth(c) ? kGood : kWarn, size: 22),
                        const SizedBox(width: 12),
                        Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                        Text(c.meterNo, style: const TextStyle(color: kMuted)),
                      ])),
                if (m.isEmpty) emptyState(ic('users'), t('box_empty')),
              ]),
            );
          },
        ),
      );
}

class BoxForm extends StatefulWidget {
  const BoxForm({super.key, this.b});
  final BoxRec? b;
  @override
  State<BoxForm> createState() => _BoxFormState();
}

class _BoxFormState extends State<BoxForm> {
  late final num = TextEditingController(text: widget.b?.number);
  late final area = TextEditingController(text: widget.b?.area);
  late final det = TextEditingController(text: widget.b?.details);
  bool busy = false;

  Future<void> save() async {
    if (num.text.trim().isEmpty) {
      toast(context, t('e_fill'));
      return;
    }
    setState(() => busy = true);
    final isNew = widget.b == null;
    final b = widget.b ?? BoxRec(id: newId(), number: '');
    b.number = num.text.trim();
    b.area = area.text.trim();
    b.details = det.text.trim();
    final e = await S.upsertBox(b, isNew: isNew);
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) {
      toast(context, e.contains('duplicate') ? t('box_dup') : errText(e));
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(title: Text(widget.b == null ? t('add_box') : t('box')), actions: [
            if (widget.b != null)
              IconButton(
                  icon: Icon(ic('trash'), size: 20, color: kBad),
                  onPressed: () async {
                    if (!await confirm(context, t('delete_box_q'))) return;
                    final e = await S.deleteBox(widget.b!);
                    if (!context.mounted) return;
                    if (e != null) {
                      toast(context, errText(e));
                    } else {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  }),
          ]),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
            Fld(num, t('box_number'), latin: true),
            Fld(area, t('area')),
            Fld(det, t('details'), lines: 3),
            const SizedBox(height: 18),
            FilledButton(onPressed: busy ? null : save, child: Text(t('save'))),
          ]),
        ),
      );
}
