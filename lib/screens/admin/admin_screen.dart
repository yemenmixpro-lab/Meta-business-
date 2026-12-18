import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stylish/constants.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({Key? key}) : super(key: key);

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _client = Supabase.instance.client;
  bool loading = true;
  Map<String, dynamic>? settings;
  List<Map<String, dynamic>> banners = [];
  List<Map<String, dynamic>> categories = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> orders = [];
  List<Map<String, dynamic>> accounts = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);
    try {
      final results = await Future.wait([
        _client.from('app_settings').select().limit(1).maybeSingle(),
        _client.from('banners').select().order('sort_order'),
        _client.from('categories').select().order('sort_order'),
        _client.from('products').select().order('created_at', ascending: false),
        _client.from('orders').select().order('created_at', ascending: false),
        _client.from('payment_accounts').select().order('sort_order'),
      ]);
      if (!mounted) return;
      setState(() {
        settings = results[0] as Map<String, dynamic>?;
        banners = List<Map<String, dynamic>>.from(results[1] as List);
        categories = List<Map<String, dynamic>>.from(results[2] as List);
        products = List<Map<String, dynamic>>.from(results[3] as List);
        orders = List<Map<String, dynamic>>.from(results[4] as List);
        accounts = List<Map<String, dynamic>>.from(results[5] as List);
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل لوحة الإدارة: $error')),
      );
    }
  }

  Future<String?> _uploadImage({required String folder}) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final extension = file.name.contains('.')
        ? file.name.split('.').last
        : 'jpg';
    final path =
        '$folder/${DateTime.now().millisecondsSinceEpoch}.${extension.toLowerCase()}';
    await _client.storage.from('meta_assets').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
        );
    return _client.storage.from('meta_assets').getPublicUrl(path);
  }

  Future<void> _saveSettings() async {
    if (settings == null) return;
    try {
      if (settings!['id'] == null) {
        await _client.from('app_settings').insert(settings);
      } else {
        await _client
            .from('app_settings')
            .update(settings)
            .eq('id', settings!['id']);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ إعدادات المتجر')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر الحفظ: $error')),
      );
    }
  }

  Future<Map<String, dynamic>?> _editRow({
    required String title,
    required List<_FieldSpec> fields,
    Map<String, dynamic>? initial,
  }) async {
    final controllers = <String, TextEditingController>{};
    for (final field in fields) {
      final value = initial?[field.key];
      controllers[field.key] =
          TextEditingController(text: value?.toString() ?? field.defaultValue);
    }
    final active = ValueNotifier<bool>(
      initial?['is_active'] as bool? ?? true,
    );

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...fields.map(
                  (field) => Padding(
                    padding: const EdgeInsets.only(bottom: defaultPadding),
                    child: TextField(
                      controller: controllers[field.key],
                      keyboardType: field.number
                          ? TextInputType.number
                          : field.multiline
                              ? TextInputType.multiline
                              : TextInputType.text,
                      maxLines: field.multiline ? 3 : 1,
                      decoration: InputDecoration(
                        labelText: field.label,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: active,
                  builder: (_, value, __) => SwitchListTile(
                    contentPadding: Edge.zero,
                    title: const Text('مفعّل'),
                    value: value,
                    onChanged: (enabled) => active.value = enabled,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final row = <String, dynamic>{};
              for (final field in fields) {
                final text = controllers[field.key]!.text.trim();
                if (field.number) {
                  row[field.key] =
                      field.decimal ? double.tryParse(text) ?? 0 : int.tryParse(text) ?? 0;
                } else {
                  row[field.key] = text;
                }
              }
              row['is_active'] = active.value;
              Navigator.pop(dialogContext, row);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    active.dispose();
    return result;
  }

  Future<void> _upsert(
    String table,
    Map<String, dynamic> row,
    Map<String, dynamic>? initial,
  ) async {
    try {
      if (initial == null) {
        await _client.from(table).insert(row);
      } else {
        await _client.from(table).update(row).eq('id', initial['id']);
      }
      await _loadAll();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر الحفظ: $error')),
      );
    }
  }

  Future<void> _delete(
      String table, Map<String, dynamic> row, String confirmName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد حذف "$confirmName"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(_, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(_, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _client.from(table).delete().eq('id', row['id']);
    await _loadAll();
  }

  Widget _settingsTab() {
    if (settings == null) {
      return const Center(child: Text('لا توجد إعدادات بعد'));
    }
    final controllers = <String, TextEditingController>{
      'app_name': TextEditingController(text: settings!['app_name']?.toString()),
      'news_ticker':
          TextEditingController(text: settings!['news_ticker']?.toString()),
      'whatsapp_support':
          TextEditingController(text: settings!['whatsapp_support']?.toString()),
      'payment_instructions': TextEditingController(
          text: settings!['payment_instructions']?.toString()),
      'maintenance_message': TextEditingController(
          text: settings!['maintenance_message']?.toString()),
      'primary_color':
          TextEditingController(text: settings!['primary_color']?.toString()),
      'background_color':
          TextEditingController(text: settings!['background_color']?.toString()),
      'currency':
          TextEditingController(text: settings!['currency']?.toString()),
    };

    return StatefulBuilder(
      builder: (context, setLocalState) => SingleChildScrollView(
        padding: const EdgeInsets.all(defaultPadding),
        child: Column(
          children: [
            _settingsField(controllers, 'app_name', 'اسم التطبيق'),
            _settingsField(controllers, 'news_ticker', 'الشريط الإخباري'),
            _settingsField(controllers, 'whatsapp_support', 'رقم واتساب الدعم'),
            _settingsField(
                controllers, 'payment_instructions', 'تعليمات الدفع', true),
            _settingsField(
                controllers, 'maintenance_message', 'رسالة الصيانة', true),
            _settingsField(controllers, 'primary_color', 'اللون الأساسي'),
            _settingsField(
                controllers, 'background_color', 'لون خلفية التطبيق'),
            _settingsField(controllers, 'currency', 'رمز العملة'),
            SwitchListTile(
              title: const Text('تشغيل التطبيق'),
              value: settings!['is_app_enabled'] as bool? ?? true,
              onChanged: (value) =>
                  setLocalState(() => settings!['is_app_enabled'] = value),
            ),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final url = await _uploadImage(folder: 'logos');
                      if (url != null) {
                        setLocalState(() => settings!['logo_url'] = url);
                      }
                    },
                    icon: const Icon(Icons.upload),
                    label: const Text('رفع الشعار'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: defaultPadding),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  for (final entry in controllers.entries) {
                    settings![entry.key] = entry.value.text.trim();
                  }
                  _saveSettings();
                },
                child: const Text('حفظ إعدادات المتجر'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingsField(
    Map<String, TextEditingController> controllers,
    String key,
    String label, [
    bool multiline = false,
  ]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: defaultPadding),
      child: TextField(
        controller: controllers[key],
        maxLines: multiline ? 3 : 1,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _listTab({
    required String table,
    required String title,
    required List<Map<String, dynamic>> rows,
    required List<_FieldSpec> fields,
    required String nameKey,
    Future<void> Function(Map<String, dynamic> row)? onUpload,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(defaultPadding),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final row = await _editRow(title: 'إضافة $title', fields: fields);
                if (row != null) await _upsert(table, row, null);
              },
              icon: const Icon(Icons.add),
              label: Text('إضافة $title'),
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('لا توجد بيانات'))
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, index) {
                    final row = rows[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: defaultPadding,
                        vertical: 6,
                      ),
                      child: ListTile(
                        title: Text(row[nameKey]?.toString() ?? title),
                        subtitle: Text(
                          row['is_active'] == false
                              ? 'مخفي'
                              : 'مفعّل - الترتيب: ${row['sort_order'] ?? 0}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (onUpload != null)
                              IconButton(
                                tooltip: 'رفع صورة',
                                onPressed: () => onUpload(row),
                                icon: const Icon(Icons.image),
                              ),
                            IconButton(
                              tooltip: 'تعديل',
                              onPressed: () async {
                                final edited = await _editRow(
                                  title: 'تعديل $title',
                                  fields: fields,
                                  initial: row,
                                );
                                if (edited != null) {
                                  await _upsert(table, edited, row);
                                }
                              },
                              icon: const Icon(Icons.edit),
                            ),
                            IconButton(
                              tooltip: 'حذف',
                              onPressed: () => _delete(
                                  table, row, row[nameKey]?.toString() ?? title),
                              icon: const Icon(Icons.delete),
                              color: Colors.red,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _uploadForRow(
      String table, Map<String, dynamic> row, String imageKey) async {
    final url = await _uploadImage(folder: table);
    if (url == null) return;
    await _client
        .from(table)
        .update({imageKey: url})
        .eq('id', row['id']);
    await _loadAll();
  }

  Widget _ordersTab() {
    return orders.isEmpty
        ? const Center(child: Text('لا توجد طلبات'))
        : ListView.builder(
            itemCount: orders.length,
            itemBuilder: (_, index) {
              final order = orders[index];
              final status = order['status']?.toString() ?? 'pending';
              return Card(
                margin: const EdgeInsets.symmetric(
                  horizontal: defaultPadding,
                  vertical: 6,
                ),
                child: ListTile(
                  title: Text(order['product_title']?.toString() ?? 'طلب'),
                  subtitle: Text(
                    'الهاتف: ${order['phone'] ?? ''}\n'
                    'البيانات: ${order['target_input'] ?? ''}\n'
                    'السعر: ${order['price'] ?? 0}',
                  ),
                  isThreeLine: true,
                  trailing: DropdownButton<String>(
                    value: ['pending', 'processing', 'completed', 'cancelled']
                            .contains(status)
                        ? status
                        : 'pending',
                    items: const [
                      DropdownMenuItem(value: 'pending', child: Text('قيد المراجعة')),
                      DropdownMenuItem(value: 'processing', child: Text('قيد التنفيذ')),
                      DropdownMenuItem(value: 'completed', child: Text('مكتمل')),
                      DropdownMenuItem(value: 'cancelled', child: Text('ملغي')),
                    ],
                    onChanged: (value) async {
                      if (value == null) return;
                      await _client
                          .from('orders')
                          .update({'status': value})
                          .eq('id', order['id']);
                      await _loadAll();
                    },
                  ),
                ),
              );
            },
          );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة إدارة ميتا بزنس'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _loadAll,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'تسجيل الخروج',
              onPressed: () async {
                await _client.auth.signOut();
                if (mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.logout),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'الإعدادات'),
              Tab(text: 'الأقسام'),
              Tab(text: 'المنتجات'),
              Tab(text: 'البنرات'),
              Tab(text: 'الدفع'),
              Tab(text: 'الطلبات'),
            ],
          ),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _settingsTab(),
                  _listTab(
                    table: 'categories',
                    title: 'قسم',
                    rows: categories,
                    nameKey: 'name',
                    fields: const [
                      _FieldSpec('name', 'اسم القسم'),
                      _FieldSpec('icon_url', 'رابط الأيقونة'),
                      _FieldSpec('sort_order', 'ترتيب الظهور',
                          number: true),
                    ],
                    onUpload: (row) =>
                        _uploadForRow('categories', row, 'icon_url'),
                  ),
                  _listTab(
                    table: 'products',
                    title: 'منتج',
                    rows: products,
                    nameKey: 'title',
                    fields: const [
                      _FieldSpec('title', 'اسم المنتج'),
                      _FieldSpec('description', 'الوصف', multiline: true),
                      _FieldSpec('price', 'السعر',
                          number: true, decimal: true),
                      _FieldSpec('category_id', 'معرف القسم'),
                      _FieldSpec('image_url', 'رابط الصورة'),
                      _FieldSpec('input_label', 'عنوان الحقل المطلوب'),
                    ],
                    onUpload: (row) =>
                        _uploadForRow('products', row, 'image_url'),
                  ),
                  _listTab(
                    table: 'banners',
                    title: 'بنر',
                    rows: banners,
                    nameKey: 'title',
                    fields: const [
                      _FieldSpec('title', 'عنوان البنر'),
                      _FieldSpec('image_url', 'رابط الصورة'),
                      _FieldSpec('link_url', 'رابط الوجهة'),
                      _FieldSpec('sort_order', 'ترتيب الظهور',
                          number: true),
                    ],
                    onUpload: (row) =>
                        _uploadForRow('banners', row, 'image_url'),
                  ),
                  _listTab(
                    table: 'payment_accounts',
                    title: 'حساب دفع',
                    rows: accounts,
                    nameKey: 'name',
                    fields: const [
                      _FieldSpec('name', 'اسم الحساب'),
                      _FieldSpec('account_number', 'رقم الحساب'),
                      _FieldSpec('instructions', 'التعليمات',
                          multiline: true),
                      _FieldSpec('sort_order', 'ترتيب الظهور',
                          number: true),
                    ],
                  ),
                  _ordersTab(),
                ],
              ),
      ),
    );
  }
}

class _FieldSpec {
  final String key;
  final String label;
  final bool multiline;
  final bool number;
  final bool decimal;
  final String defaultValue;

  const _FieldSpec(
    this.key,
    this.label, {
    this.multiline = false,
    this.number = false,
    this.decimal = false,
    this.defaultValue = '',
  });
}
