class Category {
  final String id, icon, title;
  final int sortOrder;

  Category({
    this.id = '',
    required this.icon,
    required this.title,
    this.sortOrder = 0,
  });

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id']?.toString() ?? '',
      icon: map['icon_url']?.toString() ?? '',
      title: map['name']?.toString() ?? 'قسم',
      sortOrder: (map['sort_order'] is num)
          ? (map['sort_order'] as num).toInt()
          : int.tryParse(map['sort_order']?.toString() ?? '') ?? 0,
    );
  }
}

List<Category> demo_categories = [
  Category(
    icon: "assets/icons/dress.svg",
    title: "متابعة",
  ),
  Category(
    icon: "assets/icons/shirt.svg",
    title: "ألعاب",
  ),
  Category(
    icon: "assets/icons/pants.svg",
    title: "بطاقات",
  ),
  Category(
    icon: "assets/icons/Tshirt.svg",
    title: "كورسات",
  ),
];
