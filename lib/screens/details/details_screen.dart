import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:stylish/constants.dart';
import 'package:stylish/models/Product.dart';

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({Key? key, required this.product}) : super(key: key);

  final Product product;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  final _phoneController = TextEditingController();
  final _targetController = TextEditingController();
  String paymentInstructions =
      'يرجى تنفيذ التحويل البنكي ثم رفع صورة إيصال التحويل لتأكيد الطلب.';
  String whatsappNumber = '';
  String currency = 'ر.ي';
  List<Map<String, dynamic>> paymentAccounts = [];
  XFile? receiptFile;
  bool submitting = false;
  bool favorite = false;

  bool get isSupabaseReady =>
      SUPABASE_URL.startsWith('http') &&
      SUPABASE_ANON_KEY.isNotEmpty &&
      !SUPABASE_URL.contains('SUPABASE_URL');

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    if (!isSupabaseReady) return;
    try {
      final results = await Future.wait([
        Supabase.instance.client
            .from('app_settings')
            .select()
            .limit(1)
            .maybeSingle(),
        Supabase.instance.client
            .from('payment_accounts')
            .select()
            .eq('is_active', true)
            .order('sort_order'),
      ]);
      if (!mounted) return;
      final settings = results[0] as Map<String, dynamic>?;
      setState(() {
        if (settings != null) {
          paymentInstructions =
              settings['payment_instructions']?.toString() ??
                  paymentInstructions;
          whatsappNumber = settings['whatsapp_support']?.toString() ?? '';
          currency = settings['currency']?.toString() ?? 'ر.ي';
        }
        paymentAccounts =
            List<Map<String, dynamic>>.from(results[1] as List<dynamic>);
      });
    } catch (_) {}
  }

  Future<void> _pickReceipt() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
    );
    if (file != null) setState(() => receiptFile = file);
  }

  Future<void> _submitOrder() async {
    if (_phoneController.text.trim().isEmpty ||
        _targetController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال رقم الهاتف ومعلومات الخدمة')),
      );
      return;
    }
    if (!isSupabaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إعداد مفاتيح Supabase أولاً')),
      );
      return;
    }

    setState(() => submitting = true);
    try {
      String? receiptUrl;
      if (receiptFile != null) {
        final bytes = await receiptFile!.readAsBytes();
        final extension = receiptFile!.name.contains('.')
            ? receiptFile!.name.split('.').last
            : 'jpg';
        final path =
            'receipts/${DateTime.now().millisecondsSinceEpoch}.${extension.toLowerCase()}';
        await Supabase.instance.client.storage
            .from('meta_assets')
            .uploadBinary(
              path,
              bytes,
              fileOptions: const FileOptions(
                cacheControl: '3600',
                upsert: false,
              ),
            );
        receiptUrl = Supabase.instance.client.storage
            .from('meta_assets')
            .getPublicUrl(path);
      }

      await Supabase.instance.client.from('orders').insert({
        'phone': _phoneController.text.trim(),
        'product_id': widget.product.id.isNotEmpty ? widget.product.id : null,
        'product_title': widget.product.title,
        'price': widget.product.price,
        'target_input': _targetController.text.trim(),
        'receipt_url': receiptUrl,
        'status': 'pending',
      });

      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('تم استلام طلبك'),
          content: const Text(
              'تم تأكيد إرسال الطلب بنجاح وسنقوم بمراجعته والتواصل معك قريباً.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('حسناً'),
            ),
            if (whatsappNumber.isNotEmpty)
              ElevatedButton(
                onPressed: _openWhatsApp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  shape: const StadiumBorder(),
                ),
                child: const Text('التواصل عبر واتساب'),
              ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إرسال الطلب: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _openWhatsApp() async {
    final phone = whatsappNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('https://wa.me/$phone');
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return Scaffold(
      backgroundColor: product.bgColor,
      appBar: AppBar(
        leading: const BackButton(color: Colors.black),
        actions: [
          IconButton(
            onPressed: () => setState(() => favorite = !favorite),
            icon: CircleAvatar(
              backgroundColor: favorite ? primaryColor : Colors.white,
              child: SvgPicture.asset(
                "assets/icons/Heart.svg",
                height: 20,
              ),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          product.image.startsWith('http')
              ? Image.network(
                  product.image,
                  height: MediaQuery.of(context).size.height * 0.38,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
              : Image.asset(
                  product.image.isNotEmpty
                      ? product.image
                      : 'assets/images/product_0.png',
                  height: MediaQuery.of(context).size.height * 0.38,
                  fit: BoxFit.cover,
                ),
          const SizedBox(height: defaultPadding * 1.5),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(defaultPadding,
                  defaultPadding * 2, defaultPadding, defaultPadding),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(defaultBorderRadius * 3),
                  topRight: Radius.circular(defaultBorderRadius * 3),
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(width: defaultPadding),
                      Text(
                        "${product.price.toStringAsFixed(product.price == product.price.roundToDouble() ? 0 : 2)} $currency",
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  const SizedBox(height: defaultPadding),
                  Text(
                    product.description.isNotEmpty
                        ? product.description
                        : 'أدخل بيانات الخدمة المطلوبة واتبع تعليمات الدفع لإتمام الطلب.',
                    style: const TextStyle(height: 1.5),
                  ),
                  const SizedBox(height: defaultPadding),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم هاتف المشتري',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: defaultPadding),
                  TextField(
                    controller: _targetController,
                    decoration: InputDecoration(
                      labelText: product.inputLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: defaultPadding),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(defaultPadding),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(defaultBorderRadius),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(paymentInstructions),
                        if (paymentAccounts.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          ...paymentAccounts.map(
                            (account) => Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '${account['name'] ?? ''}: '
                                '${account['account_number'] ?? ''}'
                                '${account['instructions'] != null && account['instructions'].toString().isNotEmpty ? '\n${account['instructions']}' : ''}',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: defaultPadding),
                  OutlinedButton.icon(
                    onPressed: submitting ? null : _pickReceipt,
                    icon: const Icon(Icons.upload_rounded),
                    label: Text(receiptFile == null
                        ? 'اختيار صورة إيصال التحويل'
                        : 'تم اختيار الإيصال'),
                  ),
                  const SizedBox(height: defaultPadding),
                  Center(
                    child: SizedBox(
                      width: 200,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: submitting ? null : _submitOrder,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            shape: const StadiumBorder()),
                        child: Text(submitting ? 'جاري الإرسال...' : 'تأكيد الطلب'),
                      ),
                    ),
                  )
                ],
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}
