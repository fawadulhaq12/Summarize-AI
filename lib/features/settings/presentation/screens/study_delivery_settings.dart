import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../study_plan/domain/services/study_reminders.dart';
import '../../../study_plan/presentation/providers/study_plan_provider.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

class StudyDeliverySettings extends ConsumerStatefulWidget {
  const StudyDeliverySettings({super.key});

  @override
  ConsumerState<StudyDeliverySettings> createState() =>
      _StudyDeliverySettingsState();
}

class _StudyDeliverySettingsState extends ConsumerState<StudyDeliverySettings> {
  final _limit = TextEditingController();
  final _form = GlobalKey<FormState>();
  Map<String, dynamic>? _values;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final owner = ref.read(authNotifierProvider).valueOrNull?.id;
    setState(() => _error = null);
    try {
      final values = await ref.read(studyPlanApiProvider).deliveryPreferences();
      if (!mounted || owner != ref.read(authNotifierProvider).valueOrNull?.id) {
        return;
      }
      setState(() {
        _values = values;
        _limit.text = values['daily_limit']?.toString() ?? '';
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  TimeOfDay _time(String key) {
    final minute = _values![key] as int;
    return TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  }

  Future<void> _pick(String key) async {
    final value = await showTimePicker(
      context: context,
      initialTime: _time(key),
    );
    if (value != null && mounted) {
      setState(() => _values![key] = value.hour * 60 + value.minute);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final values = _values!;
    if (values['quiet_enabled'] == true &&
        values['quiet_start'] == values['quiet_end']) {
      setState(
        () => _error = 'Choose different Quiet Hours start and end times.',
      );
      return;
    }
    final owner = ref.read(authNotifierProvider).valueOrNull?.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final timezone = await StudyReminders.timezone();
      if (!mounted || owner != ref.read(authNotifierProvider).valueOrNull?.id) {
        return;
      }
      await ref.read(studyPlanApiProvider).saveDeliveryPreferences({
        ...values,
        'timezone': timezone,
        'daily_limit': int.tryParse(_limit.text),
      });
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final values = _values;
    return AlertDialog(
      title: const Text('Study notification preferences'),
      content: values == null
          ? SizedBox(
              width: 280,
              child: _error == null
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
            )
          : SizedBox(
              width: 360,
              child: Form(
                key: _form,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Quiet Hours'),
                        value: values['quiet_enabled'] as bool,
                        onChanged: _saving
                            ? null
                            : (value) => setState(
                                () => values['quiet_enabled'] = value,
                              ),
                      ),
                      if (values['quiet_enabled'] == true) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('From'),
                          trailing: Text(_time('quiet_start').format(context)),
                          onTap: _saving ? null : () => _pick('quiet_start'),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Until'),
                          trailing: Text(_time('quiet_end').format(context)),
                          onTap: _saving ? null : () => _pick('quiet_end'),
                        ),
                      ],
                      TextFormField(
                        controller: _limit,
                        keyboardType: TextInputType.number,
                        enabled: !_saving,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Global daily limit',
                          helperText: 'Leave empty for no combined limit',
                        ),
                        validator: (value) {
                          final number = int.tryParse(value ?? '');
                          return (value?.isNotEmpty ?? false) &&
                                  (number == null || number < 1 || number > 240)
                              ? 'Enter a number from 1 to 240.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Smart Revision'),
                        subtitle: const Text(
                          'Prioritize concepts that need more practice.',
                        ),
                        value: values['smart_revision'] as bool,
                        onChanged: _saving
                            ? null
                            : (value) => setState(
                                () => values['smart_revision'] = value,
                              ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Adaptive difficulty'),
                        subtitle: const Text(
                          'Adjust future quiz material using your answers.',
                        ),
                        value: values['adaptive_difficulty'] as bool,
                        onChanged: _saving
                            ? null
                            : (value) => setState(
                                () => values['adaptive_difficulty'] = value,
                              ),
                      ),
                      const Text(
                        'Restricted reminders remain available in notification history.',
                      ),
                      if (_error != null)
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: values == null || _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
