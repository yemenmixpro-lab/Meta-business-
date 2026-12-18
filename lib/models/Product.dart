import 'package:flutter/material.dart';

class Product {
  final String id, image, title, description, inputLabel, categoryId;
  final double price;
  final Color bgColor;

  Product({
    this.id = '',
    required this.image,
    required this.title,
    required this.price,
    this.description = '',
    this.inputLabel = 'رقم الحساب أو المعرف',
    this.categoryId = '',
    this.bgColor = const Color(0xFFEFEFF2),
  });

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'خدمة',
      description: map['description']?.toString() ?? '',
      image: map['image_url']?.toString() ?? '',
      price: (map['price'] is num)
          ? (map['price'] as num).toDouble()
          : double.tryParse(map['price']?.toString() ?? '') ?? 0,
      inputLabel: map['input_label']?.toString() ?? 'رقم الحساب أو المعرف',
      categoryId: map['category_id']?.toString() ?? '',
    );
  }
}

List<Product> demo_product = [
  Product(
    image: "assets/images/product_0.png",
    title: "متابعين انستغرام",
    price: 165.0,
    bgColor: const Color(0xFFFEFBF9),
  ),
  Product(
    image: "assets/images/product_1.png",
    title: "مشاهدات تيك توك",
    price: 99.0,
  ),
  Product(
    image: "assets/images/product_2.png",
    title: "شحن فري فاير",
    price: 180.0,
    bgColor: const Color(0xFFF8FEFB),
  ),
  Product(
    image: "assets/images/product_3.png",
    title: "بطاقة جوجل بلاي",
    price: 149.0,
    bgColor: const Color(0xFFEEEEED),
  ),
];
