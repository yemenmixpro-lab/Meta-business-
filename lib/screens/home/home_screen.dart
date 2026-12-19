import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:stylish/constants.dart';
import 'package:stylish/models/Category.dart';
import 'package:stylish/models/Product.dart';
import 'package:stylish/screens/admin/admin_screen.dart';

import 'components/categories.dart';
import 'components/new_arrival_products.dart';
import 'components/popular_products.dart';
import 'components/search_form.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Category> categories = [];
  List<Product> products = [];
  List<String> banners = [];
  String newsText = '';
  bool appEnabled = true;
  bool loading = true;
  String? errorText;
  Color primary = primaryColor;
  String appName = 'ميتا بزنس';
  String logoUrl = '';
  String maintenanceMessage = 'التطبيق متوقف مؤقتاً للصيانة';
  Color background = bgColor;
  String currency = 'ر.ي';
  String searchQuery = '';
  String? selectedCategoryId;

  bool get isSupabaseReady =>
      SUPABASE_URL.startsWith('http') &&
      SUPABASE_ANON_KEY.isNotEmpty &&
      !SUPABASE_URL.contains('SUPABASE_URL');

  Color _parseColor(String? value, Color fallback) {
    if (value == null || value.isEmpty) return fallback;
    var hex = value.replaceAll('#', '').replaceAll('0x', '');
    if (hex.length == 6) hex = 'FF$hex';
    if (hex.length != 8) return fallback;
    final parsed = int.tryParse(hex, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }

  Future<void> _openAdminGate() async {
    if (!isSupabaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف مفاتيح Supabase أولاً')),
      );
      return;
    }

    final existing = Supabase.instance.client.auth.currentUser;
    if (existing != null) {
      final role = await Supabase.instance.client
          .from('admin_roles')
          .select('role')
          .eq('user_id', existing.id)
          .maybeSingle();
      if (role != null &&
          (role['role'] == 'admin' || role['role'] == 'editor')) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AdminScreen()),
        );
        return;
      }
    }

    if (!mounted) return;
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دخول المشرف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: defaultPadding),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await Supabase.instance.client.auth.signInWithPassword(
                  email: emailController.text.trim(),
                  password: passwordController.text,
                );
                final user = Supabase.instance.client.auth.currentUser;
                if (user == null) return;
                final role = await Supabase.instance.client
                    .from('admin_roles')
                    .select('role')
                    .eq('user_id', user.id)
                    .maybeSingle();
                Navigator.pop(
                  dialogContext,
                  role != null &&
                      (role['role'] == 'admin' ||
                          role['role'] == 'editor'),
                );
              } catch (_) {
                Navigator.pop(dialogContext, false);
              }
            },
            child: const Text('دخول'),
          ),
        ],
      ),
    );
    emailController.dispose();
    passwordController.dispose();
    if (result == true && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AdminScreen()),
      );
    } else if (result == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بيانات الدخول غير مصرح بها')),
      );
    }
  }

  List<Product> get filteredProducts {
    var result = products;
    if (selectedCategoryId != null && selectedCategoryId!.isNotEmpty) {
      result = result
          .where((product) => product.categoryId == selectedCategoryId)
          .toList();
    }
    if (searchQuery.trim().isNotEmpty) {
      final query = searchQuery.trim().toLowerCase();
      result = result.where((product) {
        return product.title.toLowerCase().contains(query) ||
            product.description.toLowerCase().contains(query);
      }).toList();
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  Future<void> _loadContent() async {
    if (!isSupabaseReady) {
      if (mounted) {
        setState(() {
          categories = demo_categories;
          products = demo_product;
          newsText = 'مرحباً بك في ميتا بزنس';
          loading = false;
        });
      }

      return;
    }

    try {
      final client = Supabase.instance.client;
      final results = await Future.wait([
        client
            .from('app_settings')
            .select()
            .limit(1)
            .maybeSingle(),
        client
            .from('banners')
            .select()
            .eq('is_active', true)
            .order('sort_order'),
        client
            .from('categories')
            .select()
            .order('sort_order'),
        client
            .from('products')
            .select()
            .order('created_at', ascending: false),
      ]);

      final settings = results[0] as Map<String, dynamic>?;
      final bannerRows = results[1] as List<dynamic>;
      final categoryRows = results[2] as List<dynamic>;
      final productRows = results[3] as List<dynamic>;

      if (mounted) {
        setState(() {
          newsText =
              settings?['news_ticker']?.toString() ?? 'مرحباً بك في ميتا بزنس';
          appEnabled = settings?['is_app_enabled'] as bool? ?? true;
          appName = settings?['app_name']?.toString() ?? 'ميتا بزنس';
          logoUrl = settings?['logo_url']?.toString() ?? '';
          maintenanceMessage = settings?['maintenance_message']?.toString() ??
              'التطبيق متوقف مؤقتاً للصيانة';
          currency = settings?['currency']?.toString() ?? 'ر.ي';
          primary = _parseColor(
            settings?['primary_color']?.toString(),
            primaryColor,
          );
          background = _parseColor(
            settings?['background_color']?.toString(),
            bgColor,
          );
          banners = bannerRows
              .map((row) => row['image_url']?.toString() ?? '')
              .where((url) => url.isNotEmpty)
              .toList();
          categories =
              categoryRows.map((row) => Category.fromMap(row)).toList();
          products = productRows.map((row) => Product.fromMap(row)).toList();
          if (categories.isEmpty) categories = demo_categories;
          if (products.isEmpty) products = demo_product;
          loading = false;
        });
      }
    } catch (error) {
      debugPrint('Supabase content load failed: $error');
      if (mounted) {
        setState(() {
          categories = demo_categories;
          products = demo_product;
          newsText = 'مرحباً بك في ميتا بزنس';
          errorText = 'تعذر الاتصال بالخدمات حالياً';
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: _openAdminGate,
          icon: SvgPicture.asset("assets/icons/menu.svg"),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            logoUrl.isNotEmpty
                ? Image.network(
                    logoUrl,
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Image.asset(
                      "assets/images/image_fa0f096c.jpg",
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  )
                : Image.asset(
                    "assets/images/image_fa0f096c.jpg",
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                  ),
            const SizedBox(width: defaultPadding / 2),
            Text(
              appName,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: SvgPicture.asset("assets/icons/Notification.svg"),
            onPressed: _loadContent,
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.all(defaultPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "تسوّق خدماتك",
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium!
                  .copyWith(fontWeight: FontWeight.w500, color: Colors.black),
            ),
            const Text(
              "كل ما تحتاجه في مكان واحد",
              style: TextStyle(fontSize: 18),
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: defaultPadding),
              child: SearchForm(
                onChanged: (value) =>
                    setState(() => searchQuery = value),
                onFilter: () =>
                    setState(() => selectedCategoryId = null),
              ),
            ),
            if (newsText.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    vertical: 10, horizontal: defaultPadding),
                margin: const EdgeInsets.only(bottom: defaultPadding),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius:
                      BorderRadius.all(Radius.circular(defaultBorderRadius)),
                ),
                child: Text(
                  newsText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            if (banners.isNotEmpty)
              SizedBox(
                height: 150,
                child: PageView.builder(
                  itemCount: banners.length,
                  itemBuilder: (_, index) => Padding(
                    padding: const EdgeInsets.only(bottom: defaultPadding),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.all(
                          Radius.circular(defaultBorderRadius)),
                      child: Image.network(
                        banners[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: const Color(0xFFEFEFF2),
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: defaultPadding * 2),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (!appEnabled)
                Padding(
                  padding: const EdgeInsets.only(bottom: defaultPadding),
                  child: Center(
                    child: Text(
                      maintenanceMessage,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              if (errorText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: defaultPadding),
                  child: Text(errorText!,
                      style: const TextStyle(color: Colors.red)),
                ),
              if (appEnabled) ...[
                Categories(
                  categories: categories,
                  selectedCategoryId: selectedCategoryId,
                  onCategorySelected: (categoryId) =>
                      setState(() => selectedCategoryId = categoryId),
                ),
                NewArrivalProducts(
                    products: filteredProducts, currency: currency),
                PopularProducts(
                    products: filteredProducts, currency: currency),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
