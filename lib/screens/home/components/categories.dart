import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:stylish/models/Category.dart';

import '../../../constants.dart';

class Categories extends StatelessWidget {
  const Categories({
    Key? key,
    this.categories,
    this.onCategorySelected,
    this.selectedCategoryId,
  }) : super(key: key);
  final List<Category>? categories;
  final ValueChanged<String?>? onCategorySelected;
  final String? selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: (categories ?? demo_categories).length,
        itemBuilder: (context, index) => CategoryCard(
          icon: (categories ?? demo_categories)[index].icon,
          title: (categories ?? demo_categories)[index].title,
          press: () {
            final category = (categories ?? demo_categories)[index];
            onCategorySelected?.call(
              selectedCategoryId == category.id ? null : category.id,
            );
          },
        ),
        separatorBuilder: (context, index) =>
            const SizedBox(width: defaultPadding),
      ),
    );
  }
}

class CategoryCard extends StatelessWidget {
  const CategoryCard({
    Key? key,
    required this.icon,
    required this.title,
    required this.press,
  }) : super(key: key);

  final String icon, title;
  final VoidCallback press;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: press,
      style: OutlinedButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(defaultBorderRadius)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            vertical: defaultPadding / 2, horizontal: defaultPadding / 4),
        child: Column(
          children: [
            icon.startsWith('http')
                ? (icon.toLowerCase().endsWith('.svg')
                    ? SvgPicture.network(icon, height: 32)
                    : Image.network(icon, height: 32))
                : SvgPicture.asset(icon.isNotEmpty ? icon : 'assets/icons/dress.svg'),
            const SizedBox(height: defaultPadding / 2),
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge,
            )
          ],
        ),
      ),
    );
  }
}
