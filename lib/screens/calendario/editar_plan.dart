import 'package:material_ui/material_ui.dart';

import '../../models/calendario.dart';
import '../../theme.dart';
import '../../widgets/doodle.dart';

/// Lo que devuelve la hoja: los datos para guardar, o que hay que borrarlo.
class ResultadoPlan {
  const ResultadoPlan.guardar(this.datos) : borrar = false;
  const ResultadoPlan.borrar() : datos = const {}, borrar = true;

  final Map<String, Object?> datos;
  final bool borrar;
}

/// Abre la hoja para crear un plan el día [dia], o para editar [plan].
Future<ResultadoPlan?> abrirEditorPlan(
  BuildContext context, {
  required DateTime dia,
  Plan? plan,
}) => showModalBottomSheet<ResultadoPlan>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: AppTheme.crema,
  builder: (_) => EditorPlan(dia: dia, plan: plan),
);

class EditorPlan extends StatefulWidget {
  const EditorPlan({super.key, required this.dia, this.plan});

  final DateTime dia;
  final Plan? plan;

  @override
  State<EditorPlan> createState() => _EditorPlanState();
}

class _EditorPlanState extends State<EditorPlan> {
  late final _titulo = TextEditingController(text: widget.plan?.titulo);
  late final _nota = TextEditingController(text: widget.plan?.nota);
  late TipoPlan _tipo = widget.plan?.tipo ?? TipoPlan.vernos;
  late DateTime _dia = widget.plan?.dia ?? widget.dia;
  late bool _todoElDia = widget.plan?.todoElDia ?? true;
  late TimeOfDay _hora = widget.plan == null || widget.plan!.todoElDia
      ? const TimeOfDay(hour: 20, minute: 0)
      : TimeOfDay.fromDateTime(widget.plan!.en);
  late bool _especial = widget.plan?.especial ?? false;

  @override
  void dispose() {
    _titulo.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _elegirDia() async {
    final hoy = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dia,
      firstDate: DateTime(hoy.year - 1),
      lastDate: DateTime(hoy.year + 10),
    );
    if (d != null) setState(() => _dia = d);
  }

  Future<void> _elegirHora() async {
    final h = await showTimePicker(context: context, initialTime: _hora);
    if (h != null) setState(() => _hora = h);
  }

  void _guardar() {
    final titulo = _titulo.text.trim();
    if (titulo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ponle un nombre a su plan')),
      );
      return;
    }
    final en = _todoElDia
        ? DateTime(_dia.year, _dia.month, _dia.day)
        : DateTime(_dia.year, _dia.month, _dia.day, _hora.hour, _hora.minute);
    Navigator.of(context).pop(
      ResultadoPlan.guardar(
        Plan.datos(
          titulo: titulo,
          tipo: _tipo,
          en: en,
          todoElDia: _todoElDia,
          especial: _especial,
          nota: _nota.text,
        ),
      ),
    );
  }

  Future<void> _borrar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar este plan?'),
        content: const Text('Se borra del calendario de los dos.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sí, borrar'),
          ),
        ],
      ),
    );
    if (si == true && mounted) {
      Navigator.of(context).pop(const ResultadoPlan.borrar());
    }
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.plan != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              editando ? 'Editar plan' : 'Nuevo plan',
              style: TextStyle(
                color: AppTheme.azul,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('plan-titulo'),
              controller: _titulo,
              maxLength: Plan.maxTitulo,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: '¿Qué van a hacer?',
                hintText: 'Ej.: Nos vemos en el aeropuerto',
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final t in TipoPlan.values)
                  ChoiceChip(
                    avatar: Doodle(t.icono, color: AppTheme.azul, size: 18),
                    label: Text(t.nombre),
                    selected: _tipo == t,
                    showCheckmark: false,
                    selectedColor: AppTheme.amarillo.withValues(alpha: 0.5),
                    onSelected: (_) => setState(() => _tipo = t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Doodle(Icons.edit_calendar, color: AppTheme.azul),
              title: Text(Calendario.fechaLarga(_dia)),
              subtitle: Text('${_dia.year}'),
              trailing: const Text('Cambiar'),
              onTap: _elegirDia,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Todo el día'),
              value: _todoElDia,
              onChanged: (v) => setState(() => _todoElDia = v),
            ),
            if (!_todoElDia)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Doodle(Icons.alarm, color: AppTheme.azul),
                title: Text(
                  'A las ${_hora.hour.toString().padLeft(2, '0')}:'
                  '${_hora.minute.toString().padLeft(2, '0')}',
                ),
                subtitle: const Text('Es tu hora. Tu pareja lo ve en la suya.'),
                trailing: const Text('Cambiar'),
                onTap: _elegirHora,
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cuenta regresiva en el inicio'),
              subtitle: const Text('Para lo que más esperan, como verse.'),
              value: _especial,
              onChanged: (v) => setState(() => _especial = v),
            ),
            TextField(
              controller: _nota,
              maxLength: Plan.maxNota,
              maxLines: 2,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: 'Ej.: llevar el regalo',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _todoElDia
                  ? 'Ese día les avisamos a los dos (a las 9 de tu hora).'
                  : 'Les avisamos a los dos una hora antes.',
              style: const TextStyle(color: AppTheme.gris, fontSize: 13),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey('plan-guardar'),
              onPressed: _guardar,
              child: Text(
                editando ? 'Guardar cambios' : 'Agregar al calendario',
              ),
            ),
            if (editando)
              TextButton.icon(
                onPressed: _borrar,
                icon: const Doodle(Icons.delete_outline, color: AppTheme.gris),
                label: const Text('Borrar plan'),
              ),
          ],
        ),
      ),
    );
  }
}
